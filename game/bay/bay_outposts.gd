extends Node3D
## Sprint P9 · Claimable Remote Outposts on Cliff Plateaus, Outer Sea Stacks & Thermal Vents.
## Each claimed Outpost constructs an anchored extractor rig & brass telemetry mast that feeds
## long-span inter-island aerial cableways directly into First Light Bay's Warehouse / Workbench.

const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const TerrainStamp = preload("res://game/terrain/terrain_stamp.gd")
const Palette = preload("res://game/palette.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const STEAM_PUFF_SHADER := preload("res://game/shaders/steam_puff.gdshader")

const CLAIM_COST := {"planks": 2, "scrap": 2, "brass": 1}
const OUTPOST_SHIFT_CAP := 6  ## Finite per-shift hopper stock per claimed Outpost (Sprint 08 conservation!)

const SITES := [
	{
		"id": "outpost_west_cliff",
		"kind": "cliff",
		"name": "West Overlook Outpost",
		"pos": FirstLightBay.CENTER + Vector3(-62.0, 24.0, 82.0),
		"yield": {"driftwood": 2, "scrap": 1},
		"stamp": false,  # sits right on W1 West Overlook Plateau!
	},
	{
		"id": "outpost_east_bluff",
		"kind": "cliff",
		"name": "East Bluff Quarry Post",
		"pos": FirstLightBay.CENTER + Vector3(64.0, 24.0, 76.0),
		"yield": {"scrap": 2, "brass": 1},
		"stamp": false,  # sits right on W1 East Bluff Plateau!
	},
	{
		"id": "outpost_reef_stack",
		"kind": "stack",
		"name": "North Sea-Stack Silk Extractor",
		"pos": FirstLightBay.CENTER + Vector3(-114.0, 12.0, -76.0),
		"yield": {"caldera_silk": 1, "brass": 1},
		"stamp": true,
	},
	{
		"id": "outpost_thermal_vent",
		"kind": "vent",
		"name": "Thermal Vent Ore Derrick",
		"pos": FirstLightBay.CENTER + Vector3(132.0, 11.0, -148.0),
		"yield": {"volcanic_ore": 2},
		"stamp": true,
	},
]

var _site_nodes: Dictionary = {}
var outpost_steam_gpu: Array[GPUParticles3D] = []
var outpost_keepers: Array[Dictionary] = []
var _steam_mat: ShaderMaterial
var _npr = null
var _save = null

func setup(npr_pipeline) -> void:
	_npr = npr_pipeline
	_build_sites()

func _std(col: Color, rough := 0.78, metal := 0.1) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _emissive(col: Color, energy := 1.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m

func _build_sites() -> void:
	for c in get_children():
		c.queue_free()
	_site_nodes.clear()
	outpost_steam_gpu.clear()
	outpost_keepers.clear()

	if _steam_mat == null:
		_steam_mat = ShaderMaterial.new()
		_steam_mat.shader = STEAM_PUFF_SHADER
		_steam_mat.render_priority = 1

	var iron_m := _std(Color("#363d44"), 0.58, 0.45)
	var timb_m := _std(Color("#694a34"), 0.85)
	var beacon_off := _emissive(Color("#5ce8d4"), 1.3)
	var av_tmpl := BayVisitors._get_aviator_template()

	for idx in SITES.size():
		var s: Dictionary = SITES[idx]
		var sid := str(s["id"])
		var sp: Vector3 = s["pos"]
		var root := Node3D.new()
		root.name = "Outpost_" + sid
		add_child(root)

		if bool(s["stamp"]):
			var base_p := Vector3(sp.x, 0.0, sp.z)
			TerrainStamp.build_plateau(root, Vector3.ZERO, str(s["name"]), base_p, Vector2(8.0, 8.0), sp.y, null, Color("#8a7454") if str(s["kind"]) == "vent" else Palette.SAGE, false)

		var pad := Node3D.new()
		pad.position = sp
		root.add_child(pad)

		# Timber platform & prospect stake
		var plat := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(6.2, 0.25, 6.2)
		plat.mesh = pm
		plat.material_override = timb_m
		plat.position = Vector3(0, 0.12, 0)
		pad.add_child(plat)

		# Unclaimed beacon marker vs Claimed Blender extractor rig + GPU steam + rigged Outpost Keeper!
		var stake := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.12
		sm.bottom_radius = 0.16
		sm.height = 3.2
		sm.radial_segments = 6
		stake.mesh = sm
		stake.material_override = iron_m
		stake.position = Vector3(0, 1.6, 0)
		pad.add_child(stake)

		var marker := MeshInstance3D.new()
		var mm := BoxMesh.new()
		mm.size = Vector3(0.45, 0.55, 0.45)
		marker.mesh = mm
		marker.material_override = beacon_off
		marker.position = Vector3(0, 3.45, 0)
		pad.add_child(marker)

		var rig_built := Node3D.new()
		rig_built.name = "ClaimedExtractorRig"
		rig_built.visible = false
		pad.add_child(rig_built)

		var beacon_kit := KitVisuals.build_piece_node("outpost_beacon", false)
		beacon_kit.name = "OutpostBeaconKitGLB"
		beacon_kit.position = Vector3(0.0, 0.22, 0.0)
		rig_built.add_child(beacon_kit)

		var winch_kit := KitVisuals.build_piece_node("brass_slip_winch", false)
		winch_kit.name = "OutpostWinchKitGLB"
		winch_kit.position = Vector3(2.25, 0.22, 1.15)
		winch_kit.scale = Vector3.ONE * 0.72
		winch_kit.rotation.y = -0.65
		rig_built.add_child(winch_kit)

		var is_vent := str(s["kind"]) == "vent"
		var osteam := GPUParticles3D.new()
		osteam.name = "OutpostBoilerSteam_" + sid
		osteam.position = Vector3(1.65, 2.35, 1.15)
		osteam.amount = 28
		osteam.lifetime = 4.6
		osteam.preprocess = 3.0
		osteam.emitting = true
		osteam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		osteam.visibility_aabb = AABB(Vector3(-8.0, -2.0, -8.0), Vector3(16.0, 22.0, 16.0))
		var oproc := ParticleProcessMaterial.new()
		oproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		oproc.emission_sphere_radius = 0.35
		oproc.direction = Vector3(0.22, 1.0, -0.18).normalized()
		oproc.spread = 18.0
		oproc.initial_velocity_min = 1.6
		oproc.initial_velocity_max = 2.8
		oproc.gravity = Vector3(0.25, 0.32, -0.15)
		oproc.scale_min = 0.75
		oproc.scale_max = 1.35
		var ograd := Gradient.new()
		if is_vent:
			ograd.set_color(0, Color(0.74, 0.98, 0.94, 0.0))
			ograd.add_point(0.18, Color(0.78, 0.98, 0.94, 0.78))
			ograd.set_color(1, Color(0.95, 0.98, 0.98, 0.0))
		else:
			ograd.set_color(0, Color(1.0, 0.97, 0.92, 0.0))
			ograd.add_point(0.18, Color(0.98, 0.95, 0.90, 0.76))
			ograd.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
		var ogt := GradientTexture1D.new()
		ogt.gradient = ograd
		oproc.color_ramp = ogt
		osteam.process_material = oproc
		var oq := QuadMesh.new()
		oq.size = Vector2(2.6 if is_vent else 2.0, 2.6 if is_vent else 2.0)
		oq.material = _steam_mat
		osteam.draw_pass_1 = oq
		rig_built.add_child(osteam)
		outpost_steam_gpu.append(osteam)

		if av_tmpl != null:
			var keeper := av_tmpl.instantiate() as Node3D
			if keeper != null:
				keeper.name = "OutpostKeeperAviatorGLB"
				keeper.position = Vector3(-1.85, 0.25, -1.25)
				keeper.rotation.y = 0.65 + float(idx) * 0.45
				rig_built.add_child(keeper)
				var coat_c := Color("#466a58") if idx % 2 == 0 else Color("#8a5438")
				var scarf_c := Color("#e8b64a") if idx % 2 == 0 else Color("#4ca8a0")
				_tint_keeper(keeper, _std(coat_c, 0.65, 0.05), _std(scarf_c, 0.78, 0.0))
				var ap := BayVisitors._find_anim_player(keeper)
				if ap != null:
					ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
					var clip := "Idle_Torch_Loop" if idx % 2 == 0 else "Fixing_Kneeling"
					if not ap.has_animation(clip):
						clip = "Idle_Loop"
					if ap.has_animation(clip):
						var anim := ap.get_animation(clip)
						if anim != null:
							anim.loop_mode = Animation.LOOP_LINEAR
						ap.play(clip)
						ap.advance(float(idx) * 0.6)
				outpost_keepers.append({"node": keeper, "anim": ap})

		_site_nodes[sid] = {"spec": s, "pad": pad, "rig": rig_built, "marker": marker}

	if _npr != null:
		_npr.convert_subtree(self)

func _tint_keeper(node: Node, coat_mat: Material, scarf_mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(si)
				if sm != null:
					if sm.resource_name == "AviatorJacket":
						mi.set_surface_override_material(si, coat_mat)
					elif sm.resource_name == "AviatorScarf":
						mi.set_surface_override_material(si, scarf_mat)
	for c in node.get_children():
		_tint_keeper(c, coat_mat, scarf_mat)

func tick(dt: float) -> void:
	for ok in outpost_keepers:
		var ap: AnimationPlayer = ok.get("anim", null) as AnimationPlayer
		if ap != null and is_instance_valid(ap):
			ap.advance(dt * 0.9)

func sync_atmosphere(day: float, gold: float, twi: float) -> void:
	if _steam_mat != null:
		_steam_mat.set_shader_parameter("daylight", day)
		_steam_mat.set_shader_parameter("golden", gold)
		_steam_mat.set_shader_parameter("twilight", twi)

func sync_from_save(save) -> void:
	_save = save
	for sid in _site_nodes:
		var claimed: bool = save != null and (save.claimed_outposts.has(str(sid)))
		var entry: Dictionary = _site_nodes[sid]
		(entry["rig"] as Node3D).visible = claimed
		(entry["marker"] as Node3D).visible = not claimed

func nearest_unclaimed(pos: Vector3, reach := 36.0) -> Dictionary:
	var best := {}
	var best_d := reach
	for s in SITES:
		var sid := str(s["id"])
		if _save != null and (sid in _save.claimed_outposts):
			continue
		var p: Vector3 = s["pos"]
		var d := Vector2(p.x - pos.x, p.z - pos.z).length()
		if d < best_d:
			best_d = d
			best = s
	return best

func claim_site(site_id: String, save, free_author := false) -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	for s in SITES:
		if str(s["id"]) != site_id:
			continue
		if site_id in save.claimed_outposts:
			return {"ok": false, "reason": "%s already claimed" % str(s["name"])}
		if not free_author:
			var s_pos: Vector3 = s["pos"] as Vector3
			if not BayEngineering.can_afford_expedition(save, s_pos, CLAIM_COST):
				return {"ok": false, "reason": "Need 2 Planks, 2 Scrap & 1 Brass (aboard nearby craft/skiff, local rack, or First Light stores) to claim Outpost"}
			BayEngineering.debit_expedition_cost(save, s_pos, CLAIM_COST)
		save.claimed_outposts.append(site_id)
		save.outpost_stocks[site_id] = OUTPOST_SHIFT_CAP
		sync_from_save(save)
		return {"ok": true, "msg": "Claimed %s (%d shift lots ready)! String an aerial cableway [R] to First Light or Airship Mast!" % [str(s["name"]), OUTPOST_SHIFT_CAP]}
	return {"ok": false, "reason": "Unknown outpost site"}

static func ensure_outpost_stocks(save) -> void:
	if save == null:
		return
	for sid_v in save.claimed_outposts:
		var sid := str(sid_v)
		if not save.outpost_stocks.has(sid):
			save.outpost_stocks[sid] = OUTPOST_SHIFT_CAP

static func restock_shift_outposts(save) -> int:
	## Called on each 6-minute shift rollover: stationed Outpost Keepers refill finite hoppers up to OUTPOST_SHIFT_CAP.
	if save == null:
		return 0
	var refilled := 0
	for sid_v in save.claimed_outposts:
		var sid := str(sid_v)
		var cur := int(save.outpost_stocks.get(sid, 0))
		if cur < OUTPOST_SHIFT_CAP:
			save.outpost_stocks[sid] = OUTPOST_SHIFT_CAP
			refilled += 1
	return refilled

static func remaining_units(site_id: String, save) -> int:
	if save == null or not (site_id in save.claimed_outposts):
		return 0
	ensure_outpost_stocks(save)
	return maxi(0, int(save.outpost_stocks.get(site_id, 0)))

static func consume_one_unit(site_id: String, save, ep_yield: Dictionary, cycle_idx_map: Dictionary) -> String:
	if save == null or not (site_id in save.claimed_outposts):
		return ""
	ensure_outpost_stocks(save)
	var rem := int(save.outpost_stocks.get(site_id, 0))
	if rem <= 0:
		return ""
	var y_units := FirstLightBay.pile_charge_units(ep_yield)
	if y_units.is_empty():
		return ""
	var oi := int(cycle_idx_map.get(site_id, 0))
	cycle_idx_map[site_id] = (oi + 1) % y_units.size()
	save.outpost_stocks[site_id] = rem - 1
	return y_units[oi % y_units.size()]

func claimed_endpoints(save) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if save == null:
		return out
	for s in SITES:
		var sid := str(s["id"])
		if not (sid in save.claimed_outposts):
			continue
		var p: Vector3 = s["pos"]
		out.append({
			"id": "outpost:" + sid,
			"role": "source",
			"kit_id": "outpost_site",
			"label": str(s["name"]),
			"pos": p,
			"anchor": p + Vector3(0.0, 5.75, 0.0),
			"yield": (s["yield"] as Dictionary).duplicate(),
		})
	return out
