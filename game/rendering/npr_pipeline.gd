extends RefCounted
## Sprint G1 · Forward+ & NPR Pipeline Coordinator.
## Converts opaque StandardMaterial3D surfaces onto the global 3-band Ghibli toon shader (`High`),
## attaches the Forward+-only screen-space depth + normal ink outline pass, and manages live
## per-biome 3D LUT colour grading alongside the simpler Compatibility "Low" preset.

const Biomes = preload("res://game/biomes.gd")
const BiomeLut = preload("res://game/rendering/biome_lut.gd")
const TOON_SHADER := preload("res://game/shaders/npr_toon.gdshader")
const OUTLINE_SHADER := preload("res://game/shaders/npr_outline.gdshader")
const MINT_WATER_SHADER := preload("res://game/mint_water.gdshader")
const MINT_WATER_FP_SHADER := preload("res://game/shaders/mint_water_fp.gdshader")

var renderer_name := ""
var preset := "high"
var outline_quad: MeshInstance3D
var outline_mat: ShaderMaterial
var water_mat: ShaderMaterial
var active_lut: ImageTexture3D
var lut_by_biome: Dictionary = {}
var converted_surfaces := 0

var _toon_cache: Dictionary = {}
var _toon_fast_cache: Dictionary = {}
var _last_lut_weights: Dictionary = {}
var _env: Environment

func detect_renderer() -> String:
	var rm := RenderingServer.get_current_rendering_method()
	if rm.is_empty():
		rm = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "forward_plus"))
	renderer_name = rm
	return rm

func is_forward_plus() -> bool:
	if renderer_name.is_empty():
		detect_renderer()
	return renderer_name != "gl_compatibility" and not renderer_name.contains("compatibility")

func setup(world_root: Node3D, cam: Camera3D, env: Environment, wanted_preset := "high") -> void:
	detect_renderer()
	_env = env
	preset = "low" if (wanted_preset == "low" or not is_forward_plus()) else "high"
	_ensure_luts()
	_attach_outline_pass(cam)
	apply_preset(world_root, preset)

func _ensure_luts() -> void:
	if not lut_by_biome.is_empty():
		return
	for bid in [Biomes.SUNBREAK, Biomes.CALDERA, Biomes.PIRATE_REEF, Biomes.CITADEL]:
		lut_by_biome[bid] = BiomeLut.create_for_biome(bid)
	active_lut = BiomeLut.create_for_biome(Biomes.SUNBREAK)

func _attach_outline_pass(cam: Camera3D) -> void:
	if cam == null or outline_quad != null:
		return
	if not is_forward_plus():
		return
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	outline_mat = ShaderMaterial.new()
	outline_mat.shader = OUTLINE_SHADER
	outline_mat.render_priority = 20
	outline_mat.set_shader_parameter("sil_far", 1280.0)
	outline_quad = MeshInstance3D.new()
	outline_quad.name = "NprInkOutlinePass"
	outline_quad.mesh = quad
	outline_quad.material_override = outline_mat
	outline_quad.extra_cull_margin = 16384.0
	outline_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outline_quad.position = Vector3(0.0, 0.0, -1.0)
	cam.add_child(outline_quad)

func convert_subtree(sub_root: Node) -> void:
	if sub_root == null:
		return
	if not (preset == "high" and is_forward_plus()):
		for lnode_low in sub_root.find_children("*", "OmniLight3D", true, false):
			var om_low := lnode_low as OmniLight3D
			if om_low != null and not om_low.has_meta("_no_dist_fade"):
				om_low.distance_fade_enabled = true
				om_low.distance_fade_begin = clampf(om_low.omni_range * 6.5, 110.0, 480.0)
				om_low.distance_fade_length = clampf(om_low.omni_range * 2.0, 40.0, 140.0)
		return
	var saved_cnt := converted_surfaces
	set_toon_tree(sub_root, true)
	converted_surfaces = saved_cnt + converted_surfaces

func bind_water_material(wm: ShaderMaterial) -> void:
	water_mat = wm
	if water_mat != null:
		var use_npr := (preset == "high" and is_forward_plus())
		water_mat.shader = MINT_WATER_FP_SHADER if use_npr else MINT_WATER_SHADER
		water_mat.render_priority = -10 if use_npr else 0
		water_mat.set_shader_parameter("use_depth_foam", 1.0 if use_npr else 0.0)

func apply_preset(world_root: Node3D, wanted_preset: String) -> void:
	preset = "low" if (wanted_preset == "low" or not is_forward_plus()) else "high"
	var use_npr := (preset == "high" and is_forward_plus())
	if world_root != null:
		set_toon_tree(world_root, use_npr)
	if outline_quad != null:
		outline_quad.visible = use_npr
	if outline_mat != null:
		outline_mat.set_shader_parameter("outline_strength", 0.66 if use_npr else 0.0)
	if water_mat != null:
		water_mat.shader = MINT_WATER_FP_SHADER if use_npr else MINT_WATER_SHADER
		water_mat.render_priority = -10 if use_npr else 0
		water_mat.set_shader_parameter("use_depth_foam", 1.0 if use_npr else 0.0)
	if _env != null:
		_env.adjustment_enabled = use_npr
		_env.ssao_enabled = use_npr
		if use_npr:
			_env.ssao_radius = 1.65
			_env.ssao_intensity = 0.92
			_env.ssao_power = 1.45
			_env.ssao_detail = 0.35
			_env.ssao_horizon = 0.08
		if use_npr and active_lut != null:
			_env.adjustment_color_correction = active_lut
			_env.adjustment_contrast = 1.04
			_env.adjustment_saturation = 1.06

func update_biome_lut(pos: Vector3, force := false) -> void:
	if _env == null or active_lut == null:
		return
	if not (preset == "high" and is_forward_plus()):
		_env.adjustment_enabled = false
		return
	var w: Dictionary = Biomes.weights(pos)
	var delta := 0.0
	for k in w:
		delta += absf(float(w[k]) - float(_last_lut_weights.get(k, -1.0)))
	if not force and delta < 0.08:
		return
	_last_lut_weights = w.duplicate()
	BiomeLut.update_blended(active_lut, w)
	_env.adjustment_enabled = true
	_env.adjustment_color_correction = active_lut

func set_toon_tree(root_node: Node, enable_toon: bool) -> void:
	converted_surfaces = 0
	for node in root_node.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null or mi == outline_quad:
			continue
		if mi.material_override != null:
			_convert_override(mi, enable_toon)
		var count := mi.mesh.get_surface_count()
		for si in count:
			var sm := mi.get_surface_override_material(si)
			if sm == null:
				sm = mi.mesh.surface_get_material(si)
			if enable_toon:
				if sm is StandardMaterial3D:
					var std := sm as StandardMaterial3D
					if not _is_eligible_std(std):
						continue
					var orig_key := "_npr_orig_surf_%d" % si
					if not mi.has_meta(orig_key):
						mi.set_meta(orig_key, std)
					mi.set_surface_override_material(si, _toon_from_std(std))
					converted_surfaces += 1
				elif sm is ShaderMaterial and (sm as ShaderMaterial).shader == TOON_SHADER:
					converted_surfaces += 1
			else:
				var orig_key := "_npr_orig_surf_%d" % si
				if mi.has_meta(orig_key):
					mi.set_surface_override_material(si, mi.get_meta(orig_key) as Material)
	for node_mm in root_node.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := node_mm as MultiMeshInstance3D
		if mmi == null or mmi.multimesh == null or mmi.multimesh.mesh == null:
			continue
		if mmi.material_override != null:
			_convert_geom_override(mmi, enable_toon)
	for lnode in root_node.find_children("*", "OmniLight3D", true, false):
		var om := lnode as OmniLight3D
		if om != null and not om.has_meta("_no_dist_fade"):
			om.distance_fade_enabled = true
			om.distance_fade_begin = clampf(om.omni_range * 6.5, 110.0, 480.0)
			om.distance_fade_length = clampf(om.omni_range * 2.0, 40.0, 140.0)

func _convert_geom_override(gi: GeometryInstance3D, enable_toon: bool) -> void:
	var ov := gi.material_override
	if enable_toon:
		if ov is StandardMaterial3D:
			var std := ov as StandardMaterial3D
			if not _is_eligible_std(std):
				return
			if not gi.has_meta("_npr_orig_ov"):
				gi.set_meta("_npr_orig_ov", std)
			gi.material_override = _toon_from_std(std)
			converted_surfaces += 1
		elif ov is ShaderMaterial and (ov as ShaderMaterial).shader == TOON_SHADER:
			converted_surfaces += 1
	elif gi.has_meta("_npr_orig_ov"):
		gi.material_override = gi.get_meta("_npr_orig_ov") as Material

func _convert_override(mi: MeshInstance3D, enable_toon: bool) -> void:
	_convert_geom_override(mi, enable_toon)

func _is_eligible_std(m: StandardMaterial3D) -> bool:
	if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return false
	if m.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
		return false
	if m.cull_mode != BaseMaterial3D.CULL_BACK:
		return false
	if m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return false
	return true

func _toon_from_std(m: StandardMaterial3D) -> ShaderMaterial:
	var fast_key := Vector4i(
		int(m.get_instance_id() & 0x7fffffff),
		int(m.albedo_color.to_rgba32()),
		int(m.emission_enabled) * 1024 + roundi(m.roughness * 100.0),
		int(m.emission.to_rgba32())
	)
	if _toon_fast_cache.has(fast_key):
		return _toon_fast_cache[fast_key] as ShaderMaterial
	var tex_id := m.albedo_texture.get_rid().get_id() if m.albedo_texture != null else 0
	var nor_id := m.normal_texture.get_rid().get_id() if (m.normal_enabled and m.normal_texture != null) else 0
	var rough_id := m.roughness_texture.get_rid().get_id() if m.roughness_texture != null else 0
	var world_tile := float(m.get_meta("_npr_world_tile", 0.0))
	var key := "%s|%.2f|%.2f|%d|%d|%s|%.2f|%d|%d|%d|%.2f|%.2f,%.2f|%.2f,%.2f" % [
		m.albedo_color.to_html(), m.roughness, m.metallic, int(m.vertex_color_use_as_albedo),
		int(m.emission_enabled), m.emission.to_html(), m.emission_energy_multiplier, tex_id,
		nor_id, rough_id, world_tile,
		m.uv1_scale.x, m.uv1_scale.y, m.uv1_offset.x, m.uv1_offset.y
	]
	if _toon_cache.has(key):
		var hit_sm := _toon_cache[key] as ShaderMaterial
		_toon_fast_cache[fast_key] = hit_sm
		return hit_sm
	var sm := ShaderMaterial.new()
	sm.shader = TOON_SHADER
	sm.set_shader_parameter("albedo_color", m.albedo_color)
	sm.set_shader_parameter("roughness_val", m.roughness)
	sm.set_shader_parameter("metallic_val", m.metallic)
	sm.set_shader_parameter("use_vertex_color", 1.0 if m.vertex_color_use_as_albedo else 0.0)
	sm.set_shader_parameter("uv_scale", Vector2(m.uv1_scale.x, m.uv1_scale.y))
	sm.set_shader_parameter("uv_offset", Vector2(m.uv1_offset.x, m.uv1_offset.y))
	sm.set_shader_parameter("world_uv_tile", world_tile)
	if m.albedo_texture != null:
		sm.set_shader_parameter("use_albedo_tex", 1.0)
		sm.set_shader_parameter("albedo_tex", m.albedo_texture)
	if m.normal_enabled and m.normal_texture != null:
		sm.set_shader_parameter("use_normal_tex", 1.0)
		sm.set_shader_parameter("normal_tex", m.normal_texture)
		sm.set_shader_parameter("normal_depth", clampf(m.normal_scale, 0.0, 3.0))
	if m.roughness_texture != null:
		sm.set_shader_parameter("use_rough_tex", 1.0)
		sm.set_shader_parameter("rough_tex", m.roughness_texture)
	if m.emission_enabled:
		sm.set_shader_parameter("emission_color", m.emission)
		sm.set_shader_parameter("emission_energy", m.emission_energy_multiplier)
	_toon_cache[key] = sm
	_toon_fast_cache[fast_key] = sm
	return sm
