extends Node3D
## Sprint P6 · Pirate Raids, Scout Bell Warning (>= 45 s), Automated Flak Turret Defense,
## Airborne Interception, Tribute Negotiation, Tier-1 Repairs & Peaceful Harbour Toggle.

const Palette = preload("res://game/palette.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const BayFleet = preload("res://game/bay/bay_fleet.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")
const FrontierContent = preload("res://game/frontier/frontier_content.gd")
const STEAM_PUFF_SHADER := preload("res://game/shaders/steam_puff.gdshader")

const WARNING_SECONDS := 48.0    ## Strictly >= 45 s bell warning before raid engages
const RAID_COOLDOWN := 180.0
const TURRET_RANGE_M := 250.0
const TURRET_DPS := 24.0
const PLAYER_GUN_DAMAGE := 32.0

var state := "calm"     ## "calm" | "warning" | "raid"
var target_frontier_cid := ""  ## "" = First Light Bay, non-empty = targeted claimed Frontier Hold chunk_id
var warning_left := 0.0
var raid_timer := 0.0
var next_scout_timer := 180.0
var raiders: Array[Dictionary] = []
var total_repelled := 0
var total_tributes := 0
var total_raids_hit := 0
var last_event_msg := ""

var _scout_node: Node3D
var _scout_props: Array[Node3D] = []
var _raiders_root: Node3D
var _tracer_root: Node3D
var _fx_root: Node3D
var _tracers: Array[Dictionary] = []
var _bursts: Array[Dictionary] = []
var _fire_cd := 0.0
var _gun_cd := 0.0
var _damage_cd := 0.0
var _npr = null

var _iron_mat: StandardMaterial3D
var _crimson_mat: StandardMaterial3D
var _brass_mat: StandardMaterial3D
var _tracer_mat: StandardMaterial3D
var _vfx_mat: ShaderMaterial

func setup(npr_pipeline) -> void:
	_npr = npr_pipeline
	_iron_mat = _std(Color("#252a30"), 0.72, 0.35)
	_crimson_mat = _std(Color("#b8352a"), 0.75)
	_brass_mat = _std(Palette.BRASS_BRIGHT, 0.35, 0.6)
	_tracer_mat = StandardMaterial3D.new()
	_tracer_mat.albedo_color = Color("#ffcf66")
	_tracer_mat.emission_enabled = true
	_tracer_mat.emission = Color("#ff9838")
	_tracer_mat.emission_energy_multiplier = 2.6
	_vfx_mat = ShaderMaterial.new()
	_vfx_mat.shader = STEAM_PUFF_SHADER
	_vfx_mat.render_priority = 2

	_raiders_root = Node3D.new()
	_raiders_root.name = "RaidForce"
	add_child(_raiders_root)
	_tracer_root = Node3D.new()
	_tracer_root.name = "RaidTracers"
	add_child(_tracer_root)
	_fx_root = Node3D.new()
	_fx_root.name = "RaidCombatVFX"
	add_child(_fx_root)
	_build_scout_visual()

func _std(col: Color, rough := 0.75, metal := 0.1) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _tint_corsair_gannet(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(si)
				if sm != null:
					if sm.resource_name == "SailclothCream":
						mi.set_surface_override_material(si, _iron_mat)
					elif sm.resource_name == "HandPaintedVermilion":
						mi.set_surface_override_material(si, _crimson_mat)
	for c in node.get_children():
		_tint_corsair_gannet(c)

func _build_scout_visual() -> void:
	_scout_node = Node3D.new()
	_scout_node.name = "CorsairScout"
	_scout_node.visible = false
	add_child(_scout_node)
	_scout_props.clear()
	var loaded := BayFleet.load_craft_model("gannet", _scout_props)
	if loaded != null and loaded.get_child_count() > 0:
		loaded.name = "CorsairScoutGannetGLB"
		_tint_corsair_gannet(loaded)
		_scout_node.add_child(loaded)
	else:
		var hull := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.6, 1.2, 6.2)
		hull.mesh = bm
		hull.material_override = _iron_mat
		_scout_node.add_child(hull)
		var wing := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(9.6, 0.22, 1.8)
		wing.mesh = wm
		wing.material_override = _crimson_mat
		wing.position = Vector3(0, 0.7, -0.4)
		_scout_node.add_child(wing)
	var beacon := MeshInstance3D.new()
	var lmm := BoxMesh.new()
	lmm.size = Vector3(0.42, 0.42, 0.42)
	beacon.mesh = lmm
	beacon.material_override = _tracer_mat
	beacon.position = Vector3(0, 1.75, 0.4)
	_scout_node.add_child(beacon)
	if _npr != null:
		_npr.convert_subtree(_scout_node)

func _build_raider_mesh(kind: String, out_props: Array[Node3D]) -> Node3D:
	var root := Node3D.new()
	if kind == "skiff":
		var boat := KitVisuals.build_hero_prop("corsair_gunboat")
		if boat != null:
			boat.name = "CorsairGunboatGLB"
			root.add_child(boat)
			# Dark coal exhaust smoke rising from twin ironclad stacks!
			var sp := _make_combat_smoke(Vector3(0.0, 3.85, 2.42), 18, 1.8, 0.85, false)
			sp.name = "GunboatStackSmoke"
			root.add_child(sp)
			if _npr != null:
				_npr.convert_subtree(root)
			return root
	else:
		var fighter := BayFleet.load_craft_model("gannet", out_props)
		if fighter != null and fighter.get_child_count() > 0:
			fighter.name = "CorsairRaiderGannetGLB"
			_tint_corsair_gannet(fighter)
			root.add_child(fighter)
			if _npr != null:
				_npr.convert_subtree(root)
			return root

	# Fallback procedural geometry if GLBs are missing
	var bm := BoxMesh.new()
	bm.size = Vector3(2.8, 1.25, 7.6) if kind == "skiff" else Vector3(1.8, 1.25, 6.6)
	var hull := MeshInstance3D.new()
	hull.mesh = bm
	hull.material_override = _iron_mat
	hull.position = Vector3(0, 0.75, 0)
	root.add_child(hull)
	if kind == "skiff":
		var sail := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.14, 3.6, 3.2)
		sail.mesh = sm
		sail.material_override = _crimson_mat
		sail.position = Vector3(0, 2.75, 0.2)
		root.add_child(sail)
		var gun := MeshInstance3D.new()
		var gm := CylinderMesh.new()
		gm.top_radius = 0.14
		gm.bottom_radius = 0.18
		gm.height = 2.0
		gun.mesh = gm
		gun.material_override = _brass_mat
		gun.position = Vector3(0, 1.55, -2.5)
		gun.rotation.x = PI * 0.5
		root.add_child(gun)
	else:
		var wing := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(10.2, 0.24, 1.85)
		wing.mesh = wm
		wing.material_override = _crimson_mat
		wing.position = Vector3(0, 1.55, -0.4)
		root.add_child(wing)
	if _npr != null:
		_npr.convert_subtree(root)
	return root

func _make_combat_smoke(local_pos: Vector3, count: int, life: float, quad_sz: float, with_fire: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.position = local_pos
	p.amount = count
	p.lifetime = life
	p.preprocess = life * 0.65
	p.emitting = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-8.0, -2.0, -8.0), Vector3(16.0, 18.0, 16.0))
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 0.55 if with_fire else 0.32
	proc.direction = Vector3(0.18, 1.0, -0.12).normalized()
	proc.spread = 22.0
	proc.initial_velocity_min = 1.6
	proc.initial_velocity_max = 3.2
	proc.gravity = Vector3(0.35, 0.5, -0.2)
	proc.scale_min = 0.75
	proc.scale_max = 1.35
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.45))
	sc.add_point(Vector2(0.4, 1.35))
	sc.add_point(Vector2(1.0, 2.35))
	var sct := CurveTexture.new()
	sct.curve = sc
	proc.scale_curve = sct
	var grad := Gradient.new()
	if with_fire:
		grad.set_color(0, Color(1.0, 0.66, 0.20, 0.92))
		grad.add_point(0.24, Color(0.95, 0.34, 0.14, 0.85))
		grad.add_point(0.55, Color(0.22, 0.20, 0.22, 0.68))
		grad.set_color(1, Color(0.18, 0.18, 0.20, 0.0))
	else:
		grad.set_color(0, Color(0.24, 0.22, 0.25, 0.0))
		grad.add_point(0.18, Color(0.22, 0.20, 0.24, 0.72))
		grad.add_point(0.65, Color(0.30, 0.28, 0.32, 0.42))
		grad.set_color(1, Color(0.36, 0.35, 0.38, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	proc.color_ramp = gt
	p.process_material = proc
	var q := QuadMesh.new()
	q.size = Vector2(quad_sz, quad_sz)
	q.material = _vfx_mat
	p.draw_pass_1 = q
	return p

func spawn_explosion_burst(pos: Vector3, big := false) -> GPUParticles3D:
	if _fx_root == null or _vfx_mat == null:
		return null
	var p := GPUParticles3D.new()
	p.name = "FlakExplosionBurst"
	p.position = pos
	p.amount = 42 if big else 24
	p.lifetime = 1.25 if big else 0.85
	p.one_shot = true
	p.explosiveness = 0.90
	p.emitting = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-16.0, -16.0, -16.0), Vector3(32.0, 32.0, 32.0))
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 1.1 if big else 0.65
	proc.direction = Vector3(0.0, 0.5, 0.0)
	proc.spread = 180.0
	proc.initial_velocity_min = 4.5 if big else 2.8
	proc.initial_velocity_max = 12.5 if big else 7.2
	proc.gravity = Vector3(0.0, 1.8, 0.0)
	proc.damping_min = 2.8
	proc.damping_max = 4.6
	proc.scale_min = 0.8
	proc.scale_max = 1.5
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.84, 0.36, 0.96))
	grad.add_point(0.28, Color(0.98, 0.42, 0.16, 0.88))
	grad.add_point(0.62, Color(0.20, 0.18, 0.22, 0.68))
	grad.set_color(1, Color(0.18, 0.18, 0.20, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	proc.color_ramp = gt
	p.process_material = proc
	var q := QuadMesh.new()
	var qsz := 3.6 if big else 2.2
	q.size = Vector2(qsz, qsz)
	q.material = _vfx_mat
	p.draw_pass_1 = q
	_fx_root.add_child(p)
	_bursts.append({"node": p, "ttl": p.lifetime + 0.3})
	return p

func sync_atmosphere(day: float, gold: float, twi: float) -> void:
	if _vfx_mat != null:
		_vfx_mat.set_shader_parameter("daylight", maxf(day, 0.48))
		_vfx_mat.set_shader_parameter("golden", gold)
		_vfx_mat.set_shader_parameter("twilight", twi)

func _raid_center(save = null) -> Vector3:
	if target_frontier_cid.is_empty():
		return FirstLightBay.CENTER
	var spec := ProcgenFrontier.describe_chunk_id(target_frontier_cid)
	if not spec.is_empty():
		return spec["dock_pos"] as Vector3
	return FirstLightBay.CENTER

func _raid_target_label() -> String:
	if target_frontier_cid.is_empty():
		return "First Light Bay"
	var fspec := BayEngineering.build_frontier_site_spec(target_frontier_cid)
	return "%s Frontier Hold" % str(fspec.get("short", target_frontier_cid))

func trigger_scout(save) -> Dictionary:
	if save != null and bool(save.peaceful_harbour):
		clear_active("Peaceful Harbour enabled — raids disabled.")
		return {"ok": false, "reason": "Peaceful Harbour enabled"}
	if state != "calm":
		return {"ok": false, "reason": "Scout/raid already active"}
	target_frontier_cid = ""
	var gunners := _gunner_count(save)
	var extra := 12.0 if (gunners > 0 or _has_crew(save, "crew_kip")) else 0.0
	state = "warning"
	warning_left = WARNING_SECONDS + extra
	if _scout_node != null:
		_scout_node.visible = true
	last_event_msg = "Corsair Scout spotted! Harbour bell rings %.0fs before assault." % warning_left
	return {"ok": true, "warning_seconds": warning_left, "msg": last_event_msg}

## FM-3: Telegraphed Frontier Corsair Raid launched by uncleared Pirate Havens within 2 chunks of a wealthy Frontier Hold.
func trigger_frontier_scout(chunk_id: String, save, bay_builder) -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	if bool(save.peaceful_harbour):
		clear_active("Peaceful Harbour enabled — raids disabled.")
		return {"ok": false, "reason": "Peaceful Harbour enabled"}
	if state != "calm":
		return {"ok": false, "reason": "Scout/raid already active"}
	if chunk_id.is_empty() or not (chunk_id in save.frontier_claims):
		return {"ok": false, "reason": "Frontier Island is not claimed"}
	var havens := FrontierContent.nearby_uncleared_havens(chunk_id, save)
	if havens.is_empty():
		return {"ok": false, "pacified": true, "reason": "All Pirate Havens within 2 chunks cleared — Frontier Hold pacified!"}
	var rec := FrontierContent.ensure_settlement(save, chunk_id)
	var f_pieces := FrontierContent.count_frontier_pieces(chunk_id, bay_builder)
	var wealthy := int(rec.get("level", 0)) >= 1 or bool(rec.get("mast_built", false)) or f_pieces >= 2
	if not wealthy:
		return {"ok": false, "reason": "Frontier Camp has not drawn Corsair attention yet (grow Lv 1+ or build 2+ structures)"}
	target_frontier_cid = chunk_id
	state = "warning"
	warning_left = WARNING_SECONDS
	if _scout_node != null:
		_scout_node.visible = true
		_scout_node.position = _raid_center(save) + Vector3(195.0, 42.0, -45.0)
	last_event_msg = "⚠ FRONTIER CORSAIR SCOUT from Haven %s! %.0fs warning over %s — Flak [B] / Tribute [U] / Intercept [Ctrl]!" % [
		havens[0], warning_left, _raid_target_label(),
	]
	return {"ok": true, "warning_seconds": warning_left, "haven_id": havens[0], "target_frontier_cid": chunk_id, "msg": last_event_msg}

func _has_crew(save, crew_id: String) -> bool:
	if save == null:
		return false
	var away := BayVisitors.active_flight_pilot_ids(save)
	var maint := BayVisitors.active_maint_crew_ids(save)
	var sky_ops := BayVisitors.active_skycar_operator_ids(save)
	var sky_pax := BayVisitors.active_skycar_passenger_ids(save)
	var pioneers := BayVisitors.active_pioneer_crew_ids(save)
	if away.has(crew_id) or maint.has(crew_id) or sky_ops.has(crew_id) or sky_pax.has(crew_id) or pioneers.has(crew_id):
		return false
	for r in save.residents:
		if str(r.get("id", "")) == crew_id:
			return true
	return false

func _gunner_count(save) -> int:
	if save == null:
		return 0
	var away := BayVisitors.active_flight_pilot_ids(save)
	var maint := BayVisitors.active_maint_crew_ids(save)
	var sky_ops := BayVisitors.active_skycar_operator_ids(save)
	var sky_pax := BayVisitors.active_skycar_passenger_ids(save)
	var pioneers := BayVisitors.active_pioneer_crew_ids(save)
	var c := 0
	for r in save.residents:
		var rid := str(r.get("id", ""))
		if away.has(rid) or maint.has(rid) or sky_ops.has(rid) or sky_pax.has(rid) or pioneers.has(rid):
			continue
		var job := str(r.get("job", ""))
		if job == "gunner" or (job.is_empty() and rid in ["crew_kip", "crew_ivo", "crew_nadia"]):
			c += 1
	return c

static func raid_wave_size(save, bay_builder) -> int:
	var tier := str(save.tier) if save != null else "derelict_cove"
	if tier == "sky_harbour":
		return 4
	if tier == "trading_port":
		return 3
	var pieces_count: int = bay_builder.completed_count() if bay_builder != null else 0
	if tier == "seaplane_wharf" or pieces_count >= 5:
		return 2
	return 1

func _spawn_raid_wave(save, bay_builder) -> void:
	_clear_raiders()
	state = "raid"
	raid_timer = 0.0
	_damage_cd = 2.5
	var center := _raid_center(save)
	var count := 1
	if target_frontier_cid.is_empty():
		count = raid_wave_size(save, bay_builder)
	else:
		var rec := FrontierContent.ensure_settlement(save, target_frontier_cid)
		count = clampi(1 + int(rec.get("level", 0)), 1, 3)
	var spread := 0.34
	for i in count:
		var kind := "skiff" if i % 2 == 0 else "floatplane"
		var angle := -spread * 0.5 * float(count - 1) + float(i) * spread
		var start_p := center + Vector3(sin(angle) * 185.0, 0.2 if kind == "skiff" else 22.0, -cos(angle) * 185.0)
		var r_props: Array[Node3D] = []
		var mesh := _build_raider_mesh(kind, r_props)
		mesh.position = start_p
		_raiders_root.add_child(mesh)
		raiders.append({
			"id": "raider_%d" % i,
			"kind": kind,
			"label": "Corsair Gun-Skiff" if kind == "skiff" else "Corsair Float-Raider",
			"pos": start_p,
			"hp": 90.0 if kind == "skiff" else 75.0,
			"max_hp": 90.0 if kind == "skiff" else 75.0,
			"node": mesh,
			"props": r_props,
			"attacked": false,
		})
	if _scout_node != null:
		_scout_node.visible = false
	last_event_msg = "CORSAIR RAID! %d raider%s closing on %s!" % [count, "s" if count > 1 else "", _raid_target_label()]

func _clear_raiders() -> void:
	for r in raiders:
		var n: Node3D = r.get("node")
		if n != null and is_instance_valid(n):
			n.queue_free()
	raiders.clear()

func clear_active(msg := "") -> void:
	state = "calm"
	target_frontier_cid = ""
	warning_left = 0.0
	raid_timer = 0.0
	_clear_raiders()
	if _scout_node != null:
		_scout_node.visible = false
	if not msg.is_empty():
		last_event_msg = msg

func negotiate_tribute(save) -> Dictionary:
	if state == "calm":
		return {"ok": false, "reason": "No raid threat to pay tribute for."}
	if save == null:
		return {"ok": false, "reason": "No save"}
	if int(save.scrip) >= 15:
		save.scrip -= 15
		total_tributes += 1
		clear_active("Paid 15 scrip Corsair tribute — raiders withdrew peacefully.")
		return {"ok": true, "msg": last_event_msg}
	if not target_frontier_cid.is_empty():
		var fsid_t := BayEngineering.frontier_site_id(target_frontier_cid)
		BayEngineering.sync_frontier_sites(save)
		var rk_t := BayEngineering.rack_items(save, fsid_t)
		if int(rk_t.get("driftwood", 0)) >= 3 and int(rk_t.get("scrap", 0)) >= 2:
			if BayEngineering.debit_rack(save, fsid_t, {"driftwood": 3, "scrap": 2}):
				total_tributes += 1
				clear_active("Paid local 3 Driftwood + 2 Scrap Frontier tribute — raiders withdrew peacefully.")
				return {"ok": true, "msg": last_event_msg}
		return {"ok": false, "reason": "Need 15 scrip (or 3 Driftwood + 2 Scrap in local Frontier Staging Rack) for Tribute"}
	if int(save.resources.get("driftwood", 0)) >= 3 and int(save.resources.get("scrap", 0)) >= 2:
		save.resources["driftwood"] = int(save.resources["driftwood"]) - 3
		save.resources["scrap"] = int(save.resources["scrap"]) - 2
		total_tributes += 1
		clear_active("Paid 3 Driftwood + 2 Scrap tribute — raiders withdrew peacefully.")
		return {"ok": true, "msg": last_event_msg}
	return {"ok": false, "reason": "Need 15 scrip (or 3 Driftwood + 2 Scrap) for Tribute"}

func repair_with_t1(save, bay_builder, focus_pos := FirstLightBay.CENTER) -> Dictionary:
	if save == null or bay_builder == null:
		return {"ok": false, "reason": "Nothing to repair"}
	BayEngineering.sync_frontier_sites(save)
	var fsid := BayEngineering.site_at_pos(focus_pos)
	if BayEngineering.is_frontier_site_id(fsid):
		var fcid := BayEngineering.chunk_id_from_site(fsid)
		var rec := FrontierContent.ensure_settlement(save, fcid)
		var was_blockaded := bool(rec.get("raid_blockaded", false))
		var dmg_list: Array[Dictionary] = []
		for p in bay_builder.placed:
			if str(p.get("state", "complete")) != "complete":
				continue
			if not FrontierContent.piece_matches_frontier_chunk(p["pos"] as Vector3, fcid):
				continue
			var kp: Resource = KitCatalog.get_piece(str(p["kit_id"]))
			if kp != null and int(p.get("hp", kp.max_hp)) < kp.max_hp:
				dmg_list.append(p)
		if dmg_list.is_empty() and not was_blockaded:
			return {"ok": false, "reason": "All structures at %s are at 100%% HP and unblocked" % fcid}
		var rack := BayEngineering.rack_items(save, fsid)
		if int(rack.get("driftwood", 0)) < 1 or int(rack.get("scrap", 0)) < 1:
			return {"ok": false, "reason": "Need 1 Driftwood + 1 Scrap in local Frontier Staging Rack (Tier-1 Frontier repair kit)"}
		if not BayEngineering.debit_rack(save, fsid, {"driftwood": 1, "scrap": 1}):
			return {"ok": false, "reason": "Local Frontier Staging Rack lacks 1 Driftwood + 1 Scrap"}
		for dp in dmg_list:
			var kp_f: Resource = KitCatalog.get_piece(str(dp["kit_id"]))
			if kp_f != null:
				dp["hp"] = kp_f.max_hp
		rec["raid_blockaded"] = false
		bay_builder.sync_to_save(save)
		sync_damage_visuals(bay_builder)
		var fshort := str(BayEngineering.build_frontier_site_spec(fcid).get("short", fcid))
		last_event_msg = "Mended %d Frontier structure(s) at %s with local Tier-1 kit%s!" % [
			dmg_list.size(), fshort, " & cleared Corsair blockade — shift convoys resumed" if was_blockaded else "",
		]
		return {"ok": true, "repaired": dmg_list.size(), "frontier_cid": fcid, "blockade_cleared": was_blockaded, "msg": last_event_msg}

	var damaged := 0
	for p in bay_builder.placed:
		if str(p.get("state", "complete")) != "complete":
			continue
		var ppos: Vector3 = p["pos"] as Vector3
		if Vector2(ppos.x, ppos.z).length() >= 4000.0:
			continue
		var kp: Resource = KitCatalog.get_piece(str(p["kit_id"]))
		if kp != null and int(p.get("hp", kp.max_hp)) < kp.max_hp:
			damaged += 1
	if damaged == 0:
		return {"ok": false, "reason": "All harbour structures are already at 100% HP"}
	var fl_hs: Dictionary = save.hub_states.get("far_lantern", {})
	var tender_aid := bool(fl_hs.get("second_pontoon", false)) or str(fl_hs.get("berth_priority", "")) == "tender"
	var scrap_need := 0 if tender_aid else 1
	if int(save.resources.get("driftwood", 0)) < 1 or int(save.resources.get("scrap", 0)) < scrap_need:
		return {"ok": false, "reason": "Need 1 Driftwood (Repair Tender active)" if tender_aid else "Need 1 Driftwood + 1 Scrap (Tier-1 repair kit)"}
	save.resources["driftwood"] = int(save.resources["driftwood"]) - 1
	if scrap_need > 0:
		save.resources["scrap"] = int(save.resources["scrap"]) - scrap_need
	var count := 0
	for p2 in bay_builder.placed:
		if str(p2.get("state", "complete")) != "complete":
			continue
		var ppos2: Vector3 = p2["pos"] as Vector3
		if Vector2(ppos2.x, ppos2.z).length() >= 4000.0:
			continue
		var kp2: Resource = KitCatalog.get_piece(str(p2["kit_id"]))
		if kp2 != null and int(p2.get("hp", kp2.max_hp)) < kp2.max_hp:
			p2["hp"] = kp2.max_hp
			count += 1
	bay_builder.sync_to_save(save)
	sync_damage_visuals(bay_builder)
	last_event_msg = "Mended %d damaged kit structure(s) to 100%%%s!" % [count, " [Far Lantern Repair Tender discount: 1 Wood]" if tender_aid else " with Tier-1 materials"]
	return {"ok": true, "repaired": count, "tender_aid": tender_aid, "msg": last_event_msg}

func sync_damage_visuals(bay_builder) -> void:
	if bay_builder == null:
		return
	for p in bay_builder.placed:
		if str(p.get("state", "complete")) != "complete":
			continue
		var kp: Resource = KitCatalog.get_piece(str(p["kit_id"]))
		var n: Node3D = p.get("node")
		if kp == null or n == null or not is_instance_valid(n):
			continue
		var frac := float(p.get("hp", kp.max_hp)) / float(maxi(1, kp.max_hp))
		n.rotation.z = (1.0 - frac) * 0.12
		n.rotation.x = -(1.0 - frac) * 0.08
		var dmg_fx := n.find_child("DamageFireSmoke", false, false) as GPUParticles3D
		if frac < 0.99:
			if dmg_fx == null and _vfx_mat != null:
				dmg_fx = _make_combat_smoke(Vector3(0.0, 2.2, 0.0), 28, 2.6, 1.55, true)
				dmg_fx.name = "DamageFireSmoke"
				n.add_child(dmg_fx)
		elif dmg_fx != null and is_instance_valid(dmg_fx):
			dmg_fx.emitting = false
			dmg_fx.get_parent().remove_child(dmg_fx)
			dmg_fx.queue_free()

func fire_player_guns(craft_pos: Vector3, craft_yaw: float, clock_now: float, bay_builder, save) -> String:
	if _gun_cd > 0.0:
		return ""
	_gun_cd = 0.22
	var fwd := Vector3(sin(craft_yaw), 0.0, -cos(craft_yaw))
	var hit_msg := ""
	for i in range(raiders.size() - 1, -1, -1):
		var r: Dictionary = raiders[i]
		var to_r: Vector3 = (r["pos"] as Vector3) - craft_pos
		var dist := to_r.length()
		if dist <= 165.0 and to_r.normalized().dot(fwd) >= 0.72:
			_spawn_tracer(craft_pos + Vector3.UP * 0.8, r["pos"])
			r["hp"] = float(r["hp"]) - PLAYER_GUN_DAMAGE
			spawn_explosion_burst(r["pos"] as Vector3, float(r["hp"]) <= 0.0)
			if float(r["hp"]) <= 0.0:
				hit_msg = "Splashed %s!" % str(r["label"])
				var rn: Node3D = r.get("node")
				if rn != null and is_instance_valid(rn):
					rn.queue_free()
				raiders.remove_at(i)
				if raiders.is_empty():
					total_repelled += 1
					clear_active("Corsair raid repelled by air patrol!")
			else:
				hit_msg = "Hit %s (HP %d)!" % [str(r["label"]), roundi(float(r["hp"]))]
			break
	if hit_msg.is_empty():
		_spawn_tracer(craft_pos + fwd * 3.0, craft_pos + fwd * 75.0)
	return hit_msg

func _spawn_tracer(a: Vector3, b: Vector3) -> void:
	if _tracer_root == null:
		return
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.09
	cm.bottom_radius = 0.09
	cm.height = maxf(0.5, a.distance_to(b))
	cm.radial_segments = 5
	mi.mesh = cm
	mi.material_override = _tracer_mat
	var mid := (a + b) * 0.5
	mi.position = mid
	var up := (b - a).normalized()
	var ref := Vector3.FORWARD if absf(up.dot(Vector3.UP)) > 0.9 else Vector3.UP
	var right := up.cross(ref).normalized()
	mi.basis = Basis(right, up, right.cross(up).normalized())
	_tracer_root.add_child(mi)
	_tracers.append({"node": mi, "ttl": 0.14})

func step(dt: float, clock: float, save, bay_builder, player_pos := FirstLightBay.CENTER) -> void:
	_gun_cd = maxf(0.0, _gun_cd - dt)
	for i in range(_tracers.size() - 1, -1, -1):
		var tr: Dictionary = _tracers[i]
		tr["ttl"] = float(tr["ttl"]) - dt
		if float(tr["ttl"]) <= 0.0:
			var n: Node3D = tr["node"]
			if n != null and is_instance_valid(n):
				n.queue_free()
			_tracers.remove_at(i)
	for i in range(_bursts.size() - 1, -1, -1):
		var br: Dictionary = _bursts[i]
		br["ttl"] = float(br["ttl"]) - dt
		if float(br["ttl"]) <= 0.0:
			var bn: Node3D = br["node"]
			if bn != null and is_instance_valid(bn):
				bn.queue_free()
			_bursts.remove_at(i)

	if save != null and bool(save.peaceful_harbour):
		if state != "calm":
			clear_active("Peaceful Harbour paused raids.")
		return

	var wealth_ready: bool = bay_builder != null and (bay_builder.completed_count() >= 4 or (save != null and save.tier != "derelict_cove"))
	var player_near_bay: bool = Vector2(player_pos.x - FirstLightBay.CENTER.x, player_pos.z - FirstLightBay.CENTER.z).length() <= 260.0
	if state == "calm":
		if wealth_ready and player_near_bay:
			next_scout_timer -= dt
			if next_scout_timer <= 0.0:
				trigger_scout(save)
				next_scout_timer = RAID_COOLDOWN
		elif save != null and not save.frontier_claims.is_empty() and Vector2(player_pos.x, player_pos.z).length() >= 4000.0:
			BayEngineering.sync_frontier_sites(save)
			var fsid_near := BayEngineering.site_at_pos(player_pos)
			if BayEngineering.is_frontier_site_id(fsid_near):
				var fcid_near := BayEngineering.chunk_id_from_site(fsid_near)
				if not FrontierContent.nearby_uncleared_havens(fcid_near, save).is_empty():
					var frec := FrontierContent.ensure_settlement(save, fcid_near)
					var f_wealthy := int(frec.get("level", 0)) >= 1 or bool(frec.get("mast_built", false)) or FrontierContent.count_frontier_pieces(fcid_near, bay_builder) >= 2
					if f_wealthy:
						next_scout_timer -= dt
						if next_scout_timer <= 0.0:
							trigger_frontier_scout(fcid_near, save, bay_builder)
							next_scout_timer = RAID_COOLDOWN
	elif state == "warning":
		warning_left = maxf(0.0, warning_left - dt)
		var center_w := _raid_center(save)
		if _scout_node != null and _scout_node.visible:
			var sc_ang := clock * 0.42
			_scout_node.position = center_w + Vector3(cos(sc_ang) * 195.0, 42.0 + sin(clock * 1.1) * 3.0, sin(sc_ang) * 195.0 - 45.0)
			_scout_node.rotation = Vector3(0.0, -sc_ang, 0.28)
			for sp in _scout_props:
				sp.rotation.z += dt * 36.0
		if warning_left <= 0.0:
			_spawn_raid_wave(save, bay_builder)
	elif state == "raid":
		raid_timer += dt
		var center_r := _raid_center(save)
		var target_bay := (FirstLightBay.CENTER + Vector3(0.0, 1.0, 32.0)) if target_frontier_cid.is_empty() else (center_r + Vector3(0.0, 1.0, 0.0))
		for i in range(raiders.size() - 1, -1, -1):
			var r: Dictionary = raiders[i]
			var p: Vector3 = r["pos"]
			var lane_x := (float(i) - float(maxi(1, raiders.size()) - 1) * 0.5) * 16.0
			var dest := target_bay + Vector3(lane_x, 0.2 if str(r["kind"]) == "skiff" else 16.0, -45.0)
			var spd := 9.5 if str(r["kind"]) == "skiff" else 18.0
			var to_d := dest - p
			if to_d.length() > 8.0:
				p += to_d.normalized() * spd * dt
			else:
				var orbit := Vector3(cos(clock * 0.8 + float(i)), 0.0, sin(clock * 0.8 + float(i))) * 24.0
				p = p.lerp(dest + orbit, dt * 1.2)
			r["pos"] = p
			var rn: Node3D = r.get("node")
			if rn != null:
				rn.position = p
				var dir := (dest - p)
				if dir.length_squared() > 0.2:
					rn.rotation.y = atan2(-dir.x, dir.z)
			var r_props: Array = r.get("props", [])
			for rp in r_props:
				if rp is Node3D and is_instance_valid(rp):
					(rp as Node3D).rotation.z += dt * 38.0

		# 1. Automated Flak Watch Turrets within 250 m engage incoming raiders! (First Light Gunners boost First Light turrets only!)
		var turrets: Array[Dictionary] = bay_builder.pieces_with_tag("turret") if bay_builder != null else []
		var gunner_mult := (1.0 + 0.35 * float(_gunner_count(save))) if target_frontier_cid.is_empty() else 1.0
		_fire_cd -= dt
		if _fire_cd <= 0.0 and not turrets.is_empty() and not raiders.is_empty():
			_fire_cd = 0.45
			for tb in turrets:
				if raiders.is_empty():
					break
				var kp_t: Resource = KitCatalog.get_piece(str(tb["kit_id"]))
				if kp_t == null or int(tb.get("hp", kp_t.max_hp)) <= 20:
					continue
				var tpos: Vector3 = tb["pos"]
				var r0: Dictionary = raiders[0]
				var rpos: Vector3 = r0["pos"]
				if tpos.distance_to(rpos) <= TURRET_RANGE_M:
					_spawn_tracer(tpos + Vector3.UP * 2.1, rpos + Vector3.UP * 0.9)
					r0["hp"] = float(r0["hp"]) - TURRET_DPS * gunner_mult
					spawn_explosion_burst(rpos + Vector3.UP * 1.0, float(r0["hp"]) <= 0.0)
					if float(r0["hp"]) <= 0.0:
						var dn: Node3D = r0.get("node")
						if dn != null and is_instance_valid(dn):
							dn.queue_free()
						raiders.remove_at(0)
			if raiders.is_empty():
				total_repelled += 1
				var rep_lbl := _raid_target_label()
				clear_active("Flak Watch Turrets splashed all Corsair raiders at %s!" % rep_lbl)
				return

		# 2. Uncontested raiders bombard built structures at the targeted site (hp >= 35 retained; Frontier hit also sets raid_blockaded!)
		_damage_cd -= dt
		if _damage_cd <= 0.0 and bay_builder != null and not raiders.is_empty():
			_damage_cd = 2.6
			var damaged_any := false
			var raider_in_range := false
			var is_fr_raid := not target_frontier_cid.is_empty()
			for r in raiders:
				var rp: Vector3 = r["pos"]
				if rp.distance_to(target_bay) <= 95.0:
					raider_in_range = true
					for p in bay_builder.placed:
						if str(p.get("state", "complete")) != "complete":
							continue
						var pp_v: Vector3 = p["pos"] as Vector3
						if is_fr_raid:
							if not FrontierContent.piece_matches_frontier_chunk(pp_v, target_frontier_cid):
								continue
						else:
							if Vector2(pp_v.x, pp_v.z).length() >= 4000.0:
								continue
						var kp_p: Resource = KitCatalog.get_piece(str(p["kit_id"]))
						if kp_p == null:
							continue
						var cur_hp := int(p.get("hp", kp_p.max_hp))
						if cur_hp > 35:
							p["hp"] = maxi(35, cur_hp - 40)
							_spawn_tracer(rp + Vector3.UP * 1.4, pp_v + Vector3.UP * 1.0)
							damaged_any = true
							break
			if damaged_any or (is_fr_raid and raider_in_range and save != null):
				if damaged_any:
					total_raids_hit += 1
				if is_fr_raid and save != null:
					var f_rec := FrontierContent.ensure_settlement(save, target_frontier_cid)
					if not f_rec.is_empty():
						f_rec["raid_blockaded"] = true
					last_event_msg = "%s hit! Machinery damaged & Frontier convoys BLOCKADED — repair with local Tier-1 kit [F]!" % _raid_target_label()
				else:
					last_event_msg = "Harbour structures hit! Craft [1+1] Tier-1 Driftwood+Scrap Repair or defend!"
				sync_damage_visuals(bay_builder)
				bay_builder.sync_to_save(save)

		if raid_timer >= 24.0:
			clear_active("Corsair raiders broke off and withdrew seaward.")

func damaged_count(bay_builder) -> int:
	if bay_builder == null:
		return 0
	var c := 0
	for p in bay_builder.placed:
		if str(p.get("state", "complete")) != "complete":
			continue
		var kp: Resource = KitCatalog.get_piece(str(p["kit_id"]))
		if kp != null and int(p.get("hp", kp.max_hp)) < kp.max_hp:
			c += 1
	return c

func hud_summary(bay_builder, save) -> Dictionary:
	var f_sum := FrontierContent.hud_summary(save)
	return {
		"state": state,
		"warning_left": warning_left,
		"raiders": raiders.size(),
		"damaged": damaged_count(bay_builder),
		"peaceful": bool(save.peaceful_harbour) if save != null else false,
		"target_frontier_cid": target_frontier_cid,
		"target_label": _raid_target_label(),
		"blockaded_frontier": int(f_sum.get("blockaded", 0)),
	}
