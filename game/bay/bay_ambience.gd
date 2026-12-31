extends Node3D
## Sprint G3 · Living First Light Bay Ambience & Spatial Audio Binding.
## Adds Studio Ghibli dusk life across First Light Bay:
##  - Bright cyan-blue welding arc flashes + sparks on Workbenches & Brass Winches
##  - Drifting white-cream copper boiler steam plumes (bay drydock & Wreck Field)
##  - Warm amber string-lantern festoons & water-skiff/pontoon gentle wave sway
##  - First Light Courier Rigid Dirigible patrolling twilight cliff skyline with mooring lines.

const Palette = preload("res://game/palette.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const WreckField = preload("res://game/world/wreck_field.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")
const STEAM_PUFF_SHADER := preload("res://game/shaders/steam_puff.gdshader")
const VOL_CONE_SHADER := preload("res://game/terrain/volumetric_cone.gdshader")
const SILK_SHADER := preload("res://game/terrain/stitched_silk.gdshader")

var weld_arcs: Array[Dictionary] = []
var steam_plumes: Array[Dictionary] = []
var lantern_festoons: Array[Node3D] = []
var lantern_lights: Array[OmniLight3D] = []
var dirigible_node: Node3D
var dirigible_props: Array[Node3D] = []
var dirigible_hawsers: Array[Node3D] = []
var dirigible_exhaust: Array[GPUParticles3D] = []
var dirigible_pos := FirstLightBay.CENTER + Vector3(0.0, 96.0, -210.0)
var rain_particles: GPUParticles3D = null

var _fx_root: Node3D
var _zeppelin_root: Node3D
var _npr = null
var _arc_mat: StandardMaterial3D
var _spark_mat: StandardMaterial3D
var _steam_puff_mat: ShaderMaterial
var _lantern_mat: StandardMaterial3D
var _rope_mat: StandardMaterial3D
var _allow_lights := true

func setup(npr_pipeline, allow_lights := true) -> void:
	_npr = npr_pipeline
	_allow_lights = allow_lights
	_fx_root = Node3D.new()
	_fx_root.name = "BayG3Effects"
	add_child(_fx_root)
	_zeppelin_root = Node3D.new()
	_zeppelin_root.name = "BayCourierDirigible"
	add_child(_zeppelin_root)

	_arc_mat = _emissive(Color("#88faff"), 3.8)
	_spark_mat = _emissive(Color("#5ceeff"), 3.2)
	_steam_puff_mat = ShaderMaterial.new()
	_steam_puff_mat.shader = STEAM_PUFF_SHADER
	_steam_puff_mat.render_priority = 1
	_lantern_mat = _emissive(Color("#ffbc54"), 2.4)
	_rope_mat = _std(Color("#5c4432"), 0.9)

	_build_courier_dirigible()
	_build_coastal_rain()

func _build_coastal_rain() -> void:
	rain_particles = GPUParticles3D.new()
	rain_particles.name = "CoastalRainStreaks"
	rain_particles.amount = 110
	rain_particles.lifetime = 1.25
	rain_particles.emitting = false
	rain_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain_particles.visibility_aabb = AABB(Vector3(-42.0, -24.0, -42.0), Vector3(84.0, 48.0, 84.0))
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(32.0, 2.0, 32.0)
	proc.direction = Vector3(0.18, -1.0, 0.08).normalized()
	proc.spread = 4.0
	proc.initial_velocity_min = 18.0
	proc.initial_velocity_max = 24.0
	proc.gravity = Vector3(0.0, -6.0, 0.0)
	rain_particles.process_material = proc
	var q := QuadMesh.new()
	q.size = Vector2(0.055, 1.35)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	rmat.albedo_color = Color(0.84, 0.91, 0.96, 0.42)
	q.material = rmat
	rain_particles.draw_pass_1 = q
	rain_particles.position = FirstLightBay.CENTER + Vector3(0.0, 26.0, 36.0)
	add_child(rain_particles)

func _std(col: Color, rough := 0.78, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if col.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _emissive(col: Color, energy := 1.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m

func _build_courier_dirigible() -> void:
	dirigible_node = Node3D.new()
	dirigible_node.position = dirigible_pos
	_zeppelin_root.add_child(dirigible_node)
	var hull_m := ShaderMaterial.new()
	hull_m.shader = SILK_SHADER
	hull_m.set_shader_parameter("silk_base", Color("#cbd4dc"))
	hull_m.set_shader_parameter("silk_accent", Color("#b89558"))
	hull_m.set_shader_parameter("gore_count", 18.0)
	hull_m.set_shader_parameter("ring_count", 12.0)
	hull_m.set_shader_parameter("inner_warmth", 0.24)
	hull_m.set_shader_parameter("ripple_amp", 0.004)
	var rib_m := _std(Color("#8c99a6"), 0.48, 0.22)
	var brass_m := _std(Palette.BRASS, 0.36, 0.24)
	var gondola_m := _std(Color("#523d2e"), 0.78)
	var lamp_m := _emissive(Color("#ffc466"), 2.4)

	var env_mesh := SphereMesh.new()
	env_mesh.radius = 1.0
	env_mesh.height = 2.0
	env_mesh.radial_segments = 20
	env_mesh.rings = 10
	var env := MeshInstance3D.new()
	env.mesh = env_mesh
	env.material_override = hull_m
	env.scale = Vector3(13.5, 14.5, 58.0)
	dirigible_node.add_child(env)

	for zi in [-34.0, -18.0, 0.0, 18.0, 34.0]:
		var band := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		var rx := sqrt(maxf(0.25, 1.0 - pow(zi / 58.0, 2.0))) * 13.8
		bm.top_radius = rx
		bm.bottom_radius = rx
		bm.height = 1.4
		bm.radial_segments = 16
		band.mesh = bm
		band.material_override = rib_m
		band.position = Vector3(0, 0, zi)
		band.rotation.x = PI * 0.5
		dirigible_node.add_child(band)

	# Tail fins + Dorsal rudder
	for ang in [0.0, PI * 0.5, PI, -PI * 0.5]:
		var fin := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.45, 9.5, 13.0)
		fin.mesh = fm
		fin.material_override = rib_m
		fin.position = Vector3(sin(ang) * 9.5, cos(ang) * 9.5, 44.0)
		fin.rotation.z = -ang
		dirigible_node.add_child(fin)

	# Illuminated Brass & Timber Gondola beneath envelope
	var gond := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(5.2, 4.2, 22.0)
	gond.mesh = gm
	gond.material_override = gondola_m
	gond.position = Vector3(0, -15.8, -4.0)
	dirigible_node.add_child(gond)
	for wz in [-10.0, -5.0, 0.0, 5.0]:
		for sx in [-2.68, 2.68]:
			var win := MeshInstance3D.new()
			var wm := BoxMesh.new()
			wm.size = Vector3(0.18, 1.45, 2.4)
			win.mesh = wm
			win.material_override = lamp_m
			win.position = Vector3(sx, -15.5, wz - 4.0)
			dirigible_node.add_child(win)

	# Twin side nacelle propellers + hanging mooring hawsers!
	for sx in [-12.0, 12.0]:
		var nac := MeshInstance3D.new()
		var nm := BoxMesh.new()
		nm.size = Vector3(2.2, 2.0, 5.0)
		nac.mesh = nm
		nac.material_override = brass_m
		nac.position = Vector3(sx, -11.5, 2.0)
		dirigible_node.add_child(nac)
		var prop := Node3D.new()
		prop.position = Vector3(sx, -11.5, 4.8)
		dirigible_node.add_child(prop)
		for bi in 2:
			var bl := MeshInstance3D.new()
			var blm := BoxMesh.new()
			blm.size = Vector3(4.2, 0.32, 0.1) if bi == 0 else Vector3(0.32, 4.2, 0.1)
			bl.mesh = blm
			bl.material_override = brass_m
			prop.add_child(bl)
		dirigible_props.append(prop)
		# Subtle sunlit vapour/diesel trail from each side nacelle
		var ex := GPUParticles3D.new()
		ex.name = "DirigibleExhaust_%s" % ("R" if sx > 0.0 else "L")
		ex.position = Vector3(sx, -11.4, 5.8)
		ex.amount = 14
		ex.lifetime = 2.6
		ex.preprocess = 1.6
		ex.emitting = true
		ex.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ex.visibility_aabb = AABB(Vector3(-8.0, -6.0, -2.0), Vector3(16.0, 14.0, 28.0))
		var eproc := ParticleProcessMaterial.new()
		eproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		eproc.emission_sphere_radius = 0.45
		eproc.direction = Vector3(0.0, 0.25, 1.0).normalized()
		eproc.spread = 16.0
		eproc.initial_velocity_min = 2.8
		eproc.initial_velocity_max = 5.2
		eproc.gravity = Vector3(0.0, 0.65, 1.2)
		eproc.scale_min = 0.7
		eproc.scale_max = 1.3
		var egrad := Gradient.new()
		egrad.set_color(0, Color(0.96, 0.94, 0.90, 0.0))
		egrad.add_point(0.22, Color(0.95, 0.93, 0.88, 0.52))
		egrad.set_color(1, Color(0.86, 0.88, 0.92, 0.0))
		var egt := GradientTexture1D.new()
		egt.gradient = egrad
		eproc.color_ramp = egt
		ex.process_material = eproc
		var eq := QuadMesh.new()
		eq.size = Vector2(2.1, 2.1)
		eq.material = _steam_puff_mat
		ex.draw_pass_1 = eq
		dirigible_node.add_child(ex)
		dirigible_exhaust.append(ex)
	dirigible_hawsers.clear()
	for hz in [-24.0, 16.0]:
		var piv := Node3D.new()
		piv.position = Vector3(0, -15.5, hz)
		dirigible_node.add_child(piv)
		var line := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.09
		lm.bottom_radius = 0.09
		lm.height = 38.0
		lm.radial_segments = 5
		line.mesh = lm
		line.material_override = _rope_mat
		line.position = Vector3(0, -19.0, 0.0)
		piv.add_child(line)
		# Coiled mooring loop at bottom end of hawser (Concept Art Beat 4!)
		var coil := MeshInstance3D.new()
		var cm_loop := TorusMesh.new()
		cm_loop.inner_radius = 0.45
		cm_loop.outer_radius = 0.72
		cm_loop.rings = 10
		cm_loop.ring_segments = 6
		coil.mesh = cm_loop
		coil.material_override = _rope_mat
		coil.position = Vector3(0, -37.5, 0.0)
		coil.rotation.x = PI * 0.5
		piv.add_child(coil)
		dirigible_hawsers.append(piv)
	var beam_m := ShaderMaterial.new()
	beam_m.shader = VOL_CONE_SHADER
	beam_m.set_shader_parameter("beam_color", Color("#ffdc96"))
	beam_m.set_shader_parameter("intensity", 0.56)
	beam_m.set_shader_parameter("mist_drift", 0.72)
	beam_m.render_priority = 2
	for bz in [-16.0, 8.0]:
		var beam := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.75
		cm.bottom_radius = 7.4
		cm.height = 54.0
		cm.radial_segments = 16
		cm.cap_top = false
		cm.cap_bottom = false
		beam.mesh = cm
		beam.material_override = beam_m
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.position = Vector3(0.0, -40.0, bz)
		beam.rotation = Vector3(0.12, 0.0, -0.10)
		dirigible_node.add_child(beam)
	if _npr != null:
		_npr.convert_subtree(_zeppelin_root)

func rebuild_bay_effects(bay_builder, save) -> void:
	if _fx_root == null:
		return
	for c in _fx_root.get_children():
		c.queue_free()
	weld_arcs.clear()
	steam_plumes.clear()
	lantern_festoons.clear()
	lantern_lights.clear()

	# 1. Wreck Field thermal/boiler drifting steam plume (Beat 1 Reef Salvage atmosphere)
	_spawn_steam_stack(WreckField.WRECK_CENTER + Vector3(-5.0, 4.2, 2.0), 1.45)

	var lamp_positions: Array[Vector3] = []
	if bay_builder != null:
		for rec in bay_builder.placed:
			if str(rec.get("state", "complete")) != "complete":
				continue
			var kid := str(rec["kit_id"])
			var p: Vector3 = rec["pos"]
			if kid in ["workbench_shed", "brass_slip_winch"]:
				_spawn_weld_arc(p + Vector3(0.2, 1.32, -1.25))
				_spawn_steam_stack(p + Vector3(1.25, 2.95, -0.9), 0.98)
			elif kid == "fuel_pump_dock":
				_spawn_steam_stack(p + Vector3(-0.65, 3.15, -0.75), 0.85)
			if kid in ["tavern_hall", "covered_pier", "crew_bunkhouse", "workbench_shed", "watch_lantern_shack", "market_hall", "fuel_pump_dock"]:
				lamp_positions.append(p + Vector3(0.0, 3.1, 0.0))
				if _allow_lights and kid in ["tavern_hall", "workbench_shed", "covered_pier", "market_hall", "fuel_pump_dock", "watch_lantern_shack"]:
					var gl := OmniLight3D.new()
					gl.position = p + Vector3(0.0, 2.85, -1.6)
					gl.light_color = Color("#ffba5c")
					gl.light_energy = 1.55 if kid == "tavern_hall" else 1.20
					gl.omni_range = 14.5 if kid == "tavern_hall" else 11.5
					gl.omni_attenuation = 1.6
					_fx_root.add_child(gl)
					lantern_lights.append(gl)

	# 2. Warm Amber String-Lantern Festoons connecting bustling Tier 1-2 waterfront docks & tavern!
	var tier := str(save.tier) if save != null else "derelict_cove"
	if tier != "derelict_cove":
		var wharf_a := FirstLightBay.CENTER + Vector3(-1.95, FirstLightBay.DECK_Y + 3.0, 12.0)
		var wharf_b := FirstLightBay.CENTER + Vector3(1.95, FirstLightBay.DECK_Y + 3.0, 22.0)
		var wharf_c := FirstLightBay.CENTER + Vector3(-1.95, FirstLightBay.DECK_Y + 3.0, 34.0)
		_spawn_festoon(wharf_a, wharf_b)
		_spawn_festoon(wharf_b, wharf_c)
		if _allow_lights:
			for wz in [16.0, 30.0, 48.0]:
				var wl := OmniLight3D.new()
				wl.position = FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y + 2.8, wz)
				wl.light_color = Color("#ffba56")
				wl.light_energy = 1.9
				wl.omni_range = 16.0
				_fx_root.add_child(wl)
				lantern_lights.append(wl)
	for i in range(lamp_positions.size() - 1):
		if lamp_positions[i].distance_to(lamp_positions[i + 1]) <= 42.0:
			_spawn_festoon(lamp_positions[i], lamp_positions[i + 1])

	if _npr != null:
		_npr.convert_subtree(_fx_root)

func _spawn_weld_arc(pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	_fx_root.add_child(n)
	var core := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.28, 0.28, 0.28)
	core.mesh = cm
	core.material_override = _arc_mat
	n.add_child(core)
	var sparks: Array[MeshInstance3D] = []
	var sm := BoxMesh.new()
	sm.size = Vector3(0.08, 0.08, 0.34)
	for si in 8:
		var sp := MeshInstance3D.new()
		sp.mesh = sm
		sp.material_override = _spark_mat
		sp.rotation = Vector3(float(si) * 0.6, float(si) * 1.1, float(si) * 0.4)
		n.add_child(sp)
		sparks.append(sp)
	var spark_gpu := GPUParticles3D.new()
	spark_gpu.name = "WeldSparkParticles"
	spark_gpu.amount = 32
	spark_gpu.lifetime = 0.65
	spark_gpu.emitting = true
	spark_gpu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spark_gpu.visibility_aabb = AABB(Vector3(-4.0, -3.0, -4.0), Vector3(8.0, 6.0, 8.0))
	var sp_proc := ParticleProcessMaterial.new()
	sp_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	sp_proc.direction = Vector3(0.0, 0.85, -0.45).normalized()
	sp_proc.spread = 82.0
	sp_proc.initial_velocity_min = 2.6
	sp_proc.initial_velocity_max = 6.2
	sp_proc.gravity = Vector3(0.0, -9.8, 0.0)
	sp_proc.scale_min = 0.5
	sp_proc.scale_max = 1.25
	spark_gpu.process_material = sp_proc
	var sp_q := QuadMesh.new()
	sp_q.size = Vector2(0.11, 0.22)
	var sp_mat := StandardMaterial3D.new()
	sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sp_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sp_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sp_mat.albedo_color = Color("#88f6ff")
	sp_q.material = sp_mat
	spark_gpu.draw_pass_1 = sp_q
	n.add_child(spark_gpu)
	var light: OmniLight3D = null
	if _allow_lights:
		light = OmniLight3D.new()
		light.light_color = Color("#3cf0ff")
		light.light_energy = 4.6
		light.omni_range = 14.5
		light.omni_attenuation = 1.4
		n.add_child(light)
	weld_arcs.append({"node": n, "core": core, "sparks": sparks, "gpu": spark_gpu, "light": light, "phase": float(weld_arcs.size()) * 1.3})

func _spawn_steam_stack(origin: Vector3, scale_s := 1.0) -> void:
	var p := GPUParticles3D.new()
	p.name = "SteamPlumeParticles"
	p.position = origin
	p.amount = 34
	p.lifetime = 4.4
	p.preprocess = 2.4
	p.emitting = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-6.0, -2.0, -6.0), Vector3(16.0, 18.0, 16.0))

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 0.26 * scale_s
	proc.direction = Vector3(0.38, 1.0, -0.22).normalized()
	proc.spread = 18.0
	proc.initial_velocity_min = 1.10 * scale_s
	proc.initial_velocity_max = 1.85 * scale_s
	proc.gravity = Vector3(0.24, 0.22, -0.12)
	proc.damping_min = 0.25
	proc.damping_max = 0.45
	proc.scale_min = 0.85 * scale_s
	proc.scale_max = 1.35 * scale_s
	var sc_curve := Curve.new()
	sc_curve.add_point(Vector2(0.0, 0.48))
	sc_curve.add_point(Vector2(0.45, 1.35))
	sc_curve.add_point(Vector2(1.0, 2.45))
	var sc_tex := CurveTexture.new()
	sc_tex.curve = sc_curve
	proc.scale_curve = sc_tex
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 1.0, 0.0))
	grad.add_point(0.14, Color(1.0, 1.0, 1.0, 0.88))
	grad.add_point(0.65, Color(1.0, 1.0, 1.0, 0.62))
	grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	proc.color_ramp = grad_tex
	p.process_material = proc

	var q := QuadMesh.new()
	q.size = Vector2(1.85 * scale_s, 1.85 * scale_s)
	q.material = _steam_puff_mat
	p.draw_pass_1 = q
	_fx_root.add_child(p)
	steam_plumes.append({"origin": origin, "particles": p, "scale": scale_s, "seed": float(steam_plumes.size()) * 0.9})

func sync_atmosphere(day: float, gold: float, twi: float) -> void:
	if _steam_puff_mat != null:
		_steam_puff_mat.set_shader_parameter("daylight", day)
		_steam_puff_mat.set_shader_parameter("golden", gold)
		_steam_puff_mat.set_shader_parameter("twilight", twi)
	var dusk_boost := lerpf(1.30, 0.55, clampf(day - gold * 0.55, 0.0, 1.0))
	for gl in lantern_lights:
		if gl != null and is_instance_valid(gl):
			gl.light_energy = 1.28 * dusk_boost

func _spawn_festoon(a: Vector3, b: Vector3) -> void:
	var mid := (a + b) * 0.5
	var f := Node3D.new()
	f.position = mid
	_fx_root.add_child(f)
	var wire_m := CylinderMesh.new()
	wire_m.top_radius = 0.025
	wire_m.bottom_radius = 0.025
	wire_m.height = 1.0
	wire_m.radial_segments = 5
	var bulb_m := BoxMesh.new()
	bulb_m.size = Vector3(0.22, 0.28, 0.22)
	var segs := 6
	for s in segs:
		var t0 := float(s) / float(segs)
		var t1 := float(s + 1) / float(segs)
		var p0 := a.lerp(b, t0) - Vector3.UP * (1.1 * 4.0 * t0 * (1.0 - t0))
		var p1 := a.lerp(b, t1) - Vector3.UP * (1.1 * 4.0 * t1 * (1.0 - t1))
		var w := MeshInstance3D.new()
		w.mesh = wire_m
		w.material_override = _rope_mat
		w.position = (p0 + p1) * 0.5 - mid
		var dir := p1 - p0
		var l := dir.length()
		if l > 0.01:
			var up := dir / l
			var r := up.cross(Vector3.UP if absf(up.dot(Vector3.UP)) < 0.9 else Vector3.FORWARD).normalized()
			w.basis = Basis(r, up, r.cross(up).normalized())
			w.scale = Vector3(1.0, l, 1.0)
		f.add_child(w)
		if s > 0:
			var bulb := MeshInstance3D.new()
			bulb.mesh = bulb_m
			bulb.material_override = _lantern_mat
			bulb.position = p0 - mid - Vector3.UP * 0.16
			f.add_child(bulb)
	lantern_festoons.append(f)

func weld_intensity(clock: float) -> float:
	if weld_arcs.is_empty():
		return 0.0
	var burst := fposmod(clock * 0.72, 2.2)
	return clampf(1.0 - absf(burst - 0.55) * 2.2, 0.0, 1.0)

func step(dt: float, clock: float, bay_node, skiff_node, rain_intensity := 0.0, focus_pos := FirstLightBay.CENTER) -> void:
	if rain_particles != null:
		var raining := rain_intensity > 0.25
		rain_particles.emitting = raining
		if raining:
			rain_particles.position = Vector3(focus_pos.x, maxf(focus_pos.y + 18.0, 22.0), focus_pos.z)
	# 1. Overhead silver courier dirigible drifting majestically over First Light cliffs
	var z_ang := clock * 0.032
	dirigible_pos = FirstLightBay.CENTER + Vector3(sin(z_ang) * 165.0, 88.0 + sin(clock * 0.35) * 2.2, -195.0 + cos(z_ang) * 55.0)
	if dirigible_node != null:
		dirigible_node.position = dirigible_pos
		dirigible_node.rotation = Vector3(0.0, -z_ang + PI * 0.5, sin(clock * 0.4) * 0.025)
	for pr in dirigible_props:
		pr.rotation.z += dt * 16.0
	for hi in dirigible_hawsers.size():
		var hw: Node3D = dirigible_hawsers[hi]
		hw.rotation = Vector3(0.12 + sin(clock * 0.85 + float(hi) * 1.7) * 0.06, 0.0, cos(clock * 0.72 + float(hi)) * 0.05)

	# 2. Bright blue welding spark showers on Drydock Workbenches & Winches
	var wi := weld_intensity(clock)
	for wa in weld_arcs:
		var burning := wi > 0.18
		var core: MeshInstance3D = wa["core"]
		core.visible = burning
		core.scale = Vector3.ONE * (0.7 + 0.8 * sin(clock * 46.0))
		var gpu_sp: GPUParticles3D = wa.get("gpu")
		if gpu_sp != null:
			gpu_sp.emitting = burning
		var light: OmniLight3D = wa.get("light")
		if light != null:
			light.light_energy = (4.2 + 2.2 * sin(clock * 54.0)) if burning else 0.0
		var sparks: Array = wa["sparks"]
		for si in sparks.size():
			var sp: MeshInstance3D = sparks[si]
			sp.visible = burning
			if burning:
				var st := fmod(clock * 2.9 + float(si) * 0.13, 1.0)
				var ang := float(si) * 0.78 + float(wa["phase"])
				sp.position = Vector3(cos(ang) * st * 1.45, 0.45 * sin(st * PI) - st * st * 0.7, sin(ang) * st * 1.45)

	# 3. Drifting GPU volumetric steam plumes (simulated autonomously by GPUParticles3D)

	# 4. Subtle visual pontoon / moored dory swell bob (Tier 1+ living cove feel!)
	if bay_node != null and bay_node.get("_tier1_group") != null:
		var t1: Node3D = bay_node._tier1_group
		if t1.visible:
			t1.position.y = sin(clock * 1.7) * 0.06
			t1.rotation.z = cos(clock * 1.4) * 0.025

func _pick_nearest(cur: Dictionary, pos: Vector3, focus_pos: Vector3, intensity: float, pitch := 1.0) -> Dictionary:
	var d := pos.distance_to(focus_pos)
	if not bool(cur.get("active", false)) or d < float(cur.get("_dist", 999999.0)):
		return {"active": true, "pos": pos, "intensity": intensity, "pitch": pitch, "_dist": d}
	return cur

## FM-2: Hides/restores Frontier ambience lights, weld arcs, steam stacks & festoons in sync with ProcgenFrontier.active_chunks!
func sync_frontier_fx_visibility(frontier_node) -> void:
	if _fx_root == null or not is_instance_valid(_fx_root):
		return
	for ch in _fx_root.get_children():
		if ch is Node3D:
			var cp: Vector3 = (ch as Node3D).position
			if Vector2(cp.x, cp.z).length() >= 4000.0:
				var ckey: Vector2i = ProcgenFrontier.chunk_coord(cp)
				(ch as Node3D).visible = frontier_node != null and (frontier_node.active_chunks is Dictionary) and bool((frontier_node.active_chunks as Dictionary).has(ckey))

func sync_mechanical_audio(audio, bay_builder, power_net, industry, logistics, freight, skycars, growth, sky_clock, clock: float, focus_pos: Vector3, save = null) -> void:
	## Sprint MA-6 · Binds all 7 spatial mechanical audio beds to the nearest genuinely running machinery!
	if audio == null or not audio.has_method("sync_mechanical_audio"):
		return
	var sources := {
		"mech_waterwheel": {"active": false, "pos": Vector3.ZERO, "intensity": 0.0, "pitch": 1.0, "_dist": 999999.0},
		"mech_windmill": {"active": false, "pos": Vector3.ZERO, "intensity": 0.0, "pitch": 1.0, "_dist": 999999.0},
		"mech_steam": {"active": false, "pos": Vector3.ZERO, "intensity": 0.0, "pitch": 1.0, "_dist": 999999.0},
		"mech_diesel": {"active": false, "pos": Vector3.ZERO, "intensity": 0.0, "pitch": 1.0, "_dist": 999999.0},
		"mech_gears": {"active": false, "pos": Vector3.ZERO, "intensity": 0.0, "pitch": 1.0, "_dist": 999999.0},
		"mech_cable": {"active": false, "pos": Vector3.ZERO, "intensity": 0.0, "pitch": 1.0, "_dist": 999999.0},
		"mech_skycar_bell": {"active": false, "pos": Vector3.ZERO, "intensity": 0.0, "pitch": 1.0, "_dist": 999999.0},
	}

	# 1. Power generators & transmission gearboxes / industrial stations
	if bay_builder != null and power_net != null:
		var pstat: Dictionary = power_net.node_status
		for rec in bay_builder.placed:
			if str(rec.get("state", "complete")) != "complete":
				continue
			var r_nd: Node3D = rec.get("node") as Node3D
			if r_nd != null and is_instance_valid(r_nd) and not r_nd.visible:
				continue
			var pid := str(rec.get("id", ""))
			var kid := str(rec.get("kit_id", ""))
			var pos: Vector3 = rec["pos"] as Vector3
			var st: Dictionary = pstat.get(pid, {}) as Dictionary
			var avail_tq := float(st.get("available_torque", 0.0))
			var rpm := float(st.get("rpm", 0.0))
			var jammed := bool(st.get("jammed", false))
			var st_txt := str(st.get("status", ""))
			var running_src := avail_tq > 0.5 and rpm > 0.05 and not jammed
			if kid == "waterwheel_mill" and running_src:
				var p_w := lerpf(0.85, 1.18, clampf(avail_tq / 90.0, 0.0, 1.0))
				sources["mech_waterwheel"] = _pick_nearest(sources["mech_waterwheel"], pos + Vector3(0.0, 1.4, 0.0), focus_pos, clampf(avail_tq / 85.0, 0.45, 1.0), p_w)
			elif kid == "sail_windmill" and running_src:
				var w_spd := 1.0
				if sky_clock != null and sky_clock.has_method("wind_at"):
					w_spd = (sky_clock.wind_at(pos + Vector3(0.0, 6.0, 0.0), clock) as Vector3).length()
				var p_m := clampf(0.76 + w_spd * 0.06, 0.72, 1.32)
				sources["mech_windmill"] = _pick_nearest(sources["mech_windmill"], pos + Vector3(0.0, 4.8, 0.0), focus_pos, clampf(avail_tq / 80.0, 0.40, 1.0), p_m)
			elif kid == "steam_boiler_engine" and running_src:
				sources["mech_steam"] = _pick_nearest(sources["mech_steam"], pos + Vector3(0.0, 2.2, 0.0), focus_pos, 0.85, 1.02)
			elif kid == "diesel_generator_engine" and running_src:
				sources["mech_diesel"] = _pick_nearest(sources["mech_diesel"], pos + Vector3(0.0, 1.8, 0.0), focus_pos, 0.90, 1.0)
			elif kid in ["brass_gear_wheel", "flywheel_governor", "drive_axle"] and rpm > 0.05 and not jammed:
				sources["mech_gears"] = _pick_nearest(sources["mech_gears"], pos + Vector3(0.0, 1.4, 0.0), focus_pos, 0.76, 1.04 if kid == "brass_gear_wheel" else 0.96)
			elif kid in ["sawmill_station", "foundry_furnace", "ropeworks_loft", "machine_workshop", "biofuel_still"] and st_txt == "POWERED" and not jammed:
				var ind_run := (industry != null and bool(industry.running_pids.get(pid, false)))
				if ind_run:
					sources["mech_gears"] = _pick_nearest(sources["mech_gears"], pos + Vector3(0.0, 1.5, 0.0), focus_pos, 0.82, 1.08 if kid == "machine_workshop" else 0.96)

	# 2. Regional Waterfall Flumes & Frontier Caldera Geothermal Vents activate waterwheel splash audio when visiting!
	if growth != null and growth.has_method("active_flume_positions"):
		for fpos in growth.active_flume_positions():
			if (fpos as Vector3).distance_to(focus_pos) <= 155.0:
				sources["mech_waterwheel"] = _pick_nearest(sources["mech_waterwheel"], (fpos as Vector3) + Vector3(0.0, 1.8, 0.0), focus_pos, 0.72, 1.08)
	for gpos in BayEngineering.frontier_geothermal_sites():
		if gpos.distance_to(focus_pos) <= 155.0:
			sources["mech_waterwheel"] = _pick_nearest(sources["mech_waterwheel"], gpos + Vector3(0.0, 1.8, 0.0), focus_pos, 0.78, 1.12)

	# 3. Active cableways (ONLY genuinely hauling/moving & visible trolleys — never evicted/idle/jammed lines!) & freight incline funiculars
	if logistics != null:
		for ln in logistics.links:
			var ln_id := str((ln as Dictionary).get("id", ""))
			if bool(logistics.hauling_link_ids.get(ln_id, false)):
				if logistics._link_nodes.has(ln_id):
					var vn: Dictionary = logistics._link_nodes[ln_id]
					var vrt: Node3D = vn.get("root") as Node3D
					if vrt != null and is_instance_valid(vrt) and not vrt.visible:
						continue
					var lpos := ((vn.get("p0", Vector3.ZERO) as Vector3) + (vn.get("p1", Vector3.ZERO) as Vector3)) * 0.5
					sources["mech_cable"] = _pick_nearest(sources["mech_cable"], lpos, focus_pos, 0.78, 1.0)
	if freight != null:
		for inc_id in freight._incline_status:
			var ist: Dictionary = freight._incline_status[inc_id] as Dictionary
			if bool(ist.get("moving", false)):
				var has_pos := false
				var cpos := Vector3.ZERO
				if freight._incline_visuals.has(inc_id):
					var iv: Dictionary = freight._incline_visuals[inc_id]
					var irt: Node3D = iv.get("root") as Node3D
					if irt != null and is_instance_valid(irt) and not irt.visible:
						continue
					var carts: Array = iv.get("carts", []) as Array
					if not carts.is_empty():
						var cnode: Node3D = (carts[0] as Dictionary).get("node") as Node3D
						if cnode != null and is_instance_valid(cnode):
							cpos = cnode.global_position
							has_pos = true
				if has_pos:
					sources["mech_cable"] = _pick_nearest(sources["mech_cable"], cpos, focus_pos, 0.88, 0.92)

	# 4. Active Passenger Skycars (exact schema: service_open, test_run_active, or moving cabin; strictly skip hidden/evicted Frontier lines!)
	if skycars != null and save != null:
		for lraw in (save.skycar_lines as Array):
			if not (lraw is Dictionary):
				continue
			var ld: Dictionary = lraw as Dictionary
			var lid := str(ld.get("id", ""))
			var cabs_data: Array = ld.get("cabins", []) as Array
			var c_active := bool(ld.get("service_open", false)) or bool(ld.get("test_run_active", false))
			if not c_active:
				for craw in cabs_data:
					if craw is Dictionary and str((craw as Dictionary).get("state", "")) in ["in_transit", "recalling"]:
						c_active = true
						break
			if c_active:
				var has_sc_pos := false
				var c_pos := Vector3.ZERO
				var evicted_sc := false
				if skycars._line_visuals.has(lid):
					var lv: Dictionary = skycars._line_visuals[lid] as Dictionary
					var lrt: Node3D = lv.get("root") as Node3D
					if lrt != null and is_instance_valid(lrt) and not lrt.visible:
						evicted_sc = true
					if not evicted_sc:
						var cabs: Array = lv.get("cabins", []) as Array
						if not cabs.is_empty():
							var croot: Node3D = (cabs[0] as Dictionary).get("root") as Node3D
							if croot != null and is_instance_valid(croot):
								c_pos = croot.global_position
								has_sc_pos = true
				if evicted_sc:
					continue
				if not has_sc_pos and bay_builder != null:
					var srec: Dictionary = bay_builder.find_piece(str(ld.get("station_a_pid", "")))
					if not srec.is_empty():
						var snd: Node3D = srec.get("node") as Node3D
						if snd != null and is_instance_valid(snd) and not snd.visible:
							continue
						c_pos = (srec["pos"] as Vector3) + Vector3(0.0, 3.8, 0.0)
						has_sc_pos = true
				if has_sc_pos:
					sources["mech_skycar_bell"] = _pick_nearest(sources["mech_skycar_bell"], c_pos, focus_pos, 0.84, 1.0)

	audio.sync_mechanical_audio(sources)
