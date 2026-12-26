extends Node3D
## 3D World View for Milestone R4: Roaming Red-Pennant Pirate Skiffs, 78 m Pirate Gunboat
## (The Red Brigand), 92 m Brass Charter Convoy (CSS Gilded Tariff) with slung gold cargo pod,
## golden/crimson tracer shells, live Brass Harpoon Tether cable, flak & explosion bursts.

const Combat = preload("res://game/combat_harpoon.gd")
const LivingWorld = preload("res://game/living_world.gd")
const Palette = preload("res://game/palette.gd")
const BayFleet = preload("res://game/bay/bay_fleet.gd")
const STEAM_PUFF_SHADER := preload("res://game/shaders/steam_puff.gdshader")
const VOL_CONE_SHADER := preload("res://game/terrain/volumetric_cone.gdshader")

var _mats: Dictionary = {}
var _actor_nodes: Dictionary = {}  # id -> {root, cargo_pod, props}
var _proj_pool: Array[MeshInstance3D] = []
var _fx_pool: Array[MeshInstance3D] = []
var _gpu_bursts: Array[Dictionary] = []
var _vfx_mat: ShaderMaterial
var _npr = null
var skiff_glb_count := 0
var gpu_bursts_spawned := 0
var _harpoon_mesh: ImmediateMesh
var _harpoon_inst: MeshInstance3D

func setup(npr_pipeline) -> void:
	_npr = npr_pipeline

func _ready() -> void:
	_vfx_mat = ShaderMaterial.new()
	_vfx_mat.shader = STEAM_PUFF_SHADER
	_vfx_mat.render_priority = 2
	_harpoon_mesh = ImmediateMesh.new()
	_harpoon_inst = MeshInstance3D.new()
	_harpoon_inst.mesh = _harpoon_mesh
	var hmat := StandardMaterial3D.new()
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hmat.albedo_color = Palette.BRASS_BRIGHT
	hmat.emission_enabled = true
	hmat.emission = Palette.AMBER_GLOW
	hmat.emission_energy_multiplier = 1.8
	_harpoon_inst.material_override = hmat
	add_child(_harpoon_inst)

	# Pre-allocate lean tracer & burst pools for zero runtime allocation spikes
	var tracer_box := BoxMesh.new()
	tracer_box.size = Vector3(0.45, 0.45, 5.4)
	for _i in 48:
		var mi := MeshInstance3D.new()
		mi.mesh = tracer_box
		mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_proj_pool.append(mi)

	var fx_sphere := SphereMesh.new()
	fx_sphere.radius = 1.0
	fx_sphere.height = 2.0
	fx_sphere.radial_segments = 10
	fx_sphere.rings = 6
	for _i in 20:
		var fi := MeshInstance3D.new()
		fi.mesh = fx_sphere
		fi.visible = false
		fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(fi)
		_fx_pool.append(fi)

func _mat(key: String, col: Color, rough := 0.80, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	_mats[key] = m
	return m

func _box(parent: Node3D, sz: Vector3, p: Vector3, mat: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = mat
	mi.position = p
	parent.add_child(mi)
	return mi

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

func _make_exhaust_plume(local_pos: Vector3, is_pirate: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "WarshipSternExhaust"
	p.position = local_pos
	p.amount = 22
	p.lifetime = 3.2
	p.preprocess = 2.0
	p.emitting = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-12.0, -6.0, -4.0), Vector3(24.0, 20.0, 42.0))
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 1.1
	proc.direction = Vector3(0.0, 0.35, 1.0).normalized()
	proc.spread = 18.0
	proc.initial_velocity_min = 3.5
	proc.initial_velocity_max = 6.5
	proc.gravity = Vector3(0.0, 1.2, 1.6)
	proc.scale_min = 0.85
	proc.scale_max = 1.45
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.55))
	sc.add_point(Vector2(0.5, 1.45))
	sc.add_point(Vector2(1.0, 2.35))
	var sct := CurveTexture.new()
	sct.curve = sc
	proc.scale_curve = sct
	var grad := Gradient.new()
	if is_pirate:
		grad.set_color(0, Color(0.26, 0.22, 0.24, 0.0))
		grad.add_point(0.18, Color(0.24, 0.20, 0.22, 0.74))
		grad.add_point(0.65, Color(0.32, 0.28, 0.30, 0.44))
		grad.set_color(1, Color(0.36, 0.34, 0.36, 0.0))
	else:
		grad.set_color(0, Color(0.95, 0.94, 0.90, 0.0))
		grad.add_point(0.18, Color(0.94, 0.92, 0.88, 0.68))
		grad.add_point(0.65, Color(0.82, 0.84, 0.88, 0.38))
		grad.set_color(1, Color(0.76, 0.80, 0.86, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	proc.color_ramp = gt
	p.process_material = proc
	var q := QuadMesh.new()
	q.size = Vector2(3.8, 3.8)
	q.material = _vfx_mat
	p.draw_pass_1 = q
	return p

func _spawn_gpu_burst(pos: Vector3, fkind: String) -> void:
	if _vfx_mat == null or _gpu_bursts.size() >= 16:
		return
	var is_exp := (fkind == "explosion")
	var p := GPUParticles3D.new()
	p.name = "CombatGPUBurst"
	p.position = pos
	p.amount = 36 if is_exp else 20
	p.lifetime = 1.25 if is_exp else 0.75
	p.one_shot = true
	p.explosiveness = 0.92
	p.emitting = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-18.0, -18.0, -18.0), Vector3(36.0, 36.0, 36.0))
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 1.4 if is_exp else 0.75
	proc.direction = Vector3(0.0, 0.45, 0.0)
	proc.spread = 180.0
	proc.initial_velocity_min = 5.5 if is_exp else 3.0
	proc.initial_velocity_max = 15.0 if is_exp else 8.5
	proc.gravity = Vector3(0.0, 2.0, 0.0)
	proc.damping_min = 2.6
	proc.damping_max = 4.2
	proc.scale_min = 0.85
	proc.scale_max = 1.65
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.86, 0.42, 0.96))
	grad.add_point(0.28, Color(0.98, 0.44, 0.16, 0.88))
	grad.add_point(0.62, Color(0.22, 0.20, 0.24, 0.68))
	grad.set_color(1, Color(0.20, 0.20, 0.22, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	proc.color_ramp = gt
	p.process_material = proc
	var q := QuadMesh.new()
	var qsz := 4.8 if is_exp else 2.4
	q.size = Vector2(qsz, qsz)
	q.material = _vfx_mat
	p.draw_pass_1 = q
	add_child(p)
	_gpu_bursts.append({"node": p, "ttl": p.lifetime + 0.25})
	gpu_bursts_spawned += 1

func sync_atmosphere(day: float, gold: float, twi: float) -> void:
	if _vfx_mat != null:
		_vfx_mat.set_shader_parameter("daylight", maxf(day, 0.46))
		_vfx_mat.set_shader_parameter("golden", gold)
		_vfx_mat.set_shader_parameter("twilight", twi)

func _build_actor(a: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = str(a["id"])
	add_child(root)
	var kind := str(a["kind"])
	var crimson := _mat("pir_crimson", Color("#b83529"), 0.76)
	var dark_hull := _mat("pir_dark", Color("#2a2628"), 0.78)
	var brass := _mat("pir_brass", Palette.BRASS, 0.38, 0.62)
	var cream := _mat("pir_cream", Palette.PARCHMENT, 0.82)
	var glow := _mat("pir_glow", Palette.AMBER_GLOW, 0.35, 0.0, 1.65)
	var cargo_pod: Node3D = null
	var props: Array[Node3D] = []

	match kind:
		"skiff":
			# Sculpted Red-Pennant Corsair Float-Fighter (tinted Blender gannet.glb with fallback!)
			var fighter := BayFleet.load_craft_model("gannet", props)
			if fighter != null and fighter.get_child_count() > 0:
				fighter.name = "CorsairSkiffGannetGLB"
				fighter.scale = Vector3.ONE * 1.18
				_tint_corsair_gannet(fighter, dark_hull, crimson)
				root.add_child(fighter)
				skiff_glb_count += 1
			else:
				_box(root, Vector3(2.2, 1.6, 10.5), Vector3.ZERO, crimson)
				_box(root, Vector3(13.8, 0.32, 2.3), Vector3(0, 0.85, -0.6), crimson)
				_box(root, Vector3(3.4, 0.36, 2.35), Vector3(0, 0.87, -0.6), cream)
				_box(root, Vector3(4.5, 0.25, 1.1), Vector3(0, 0.8, 4.6), dark_hull)
				_box(root, Vector3(0.28, 1.8, 1.5), Vector3(0, 1.5, 4.5), crimson)
				for side in [-1.0, 1.0]:
					_box(root, Vector3(0.9, 0.8, 5.2), Vector3(float(side) * 2.2, -1.6, -0.4), dark_hull)
				var prop := Node3D.new()
				prop.position = Vector3(0, 0.1, -5.6)
				root.add_child(prop)
				_box(prop, Vector3(0.28, 3.2, 0.14), Vector3.ZERO, brass)
				props.append(prop)

		"gunboat", "convoy":
			# Colossal 78–92 m Armed Airship with slung snatchable Cargo Pod, stern exhaust & searchlight!
			var is_pirate := kind == "gunboat"
			var bag_len := 78.0 if is_pirate else 92.0
			var env := SphereMesh.new()
			env.radius = bag_len * 0.17
			env.height = bag_len * 0.34
			env.radial_segments = 20
			env.rings = 10
			var bm := MeshInstance3D.new()
			bm.mesh = env
			bm.material_override = LivingWorld.make_silk_material(Color("#2a2628"), Color("#c43628"), Color("#523232"), 0.0, 0.14) if is_pirate else LivingWorld.make_silk_material(Color("#d9a44c"), Color("#b88232"), Color("#f2cf7c"), 0.0, 0.22)
			bm.position = Vector3(0, 14.0, 0)
			bm.scale = Vector3(0.92, 0.90, 2.9)
			root.add_child(bm)
			var st := MeshInstance3D.new()
			st.mesh = env
			st.material_override = crimson if is_pirate else brass
			st.position = Vector3(0, 14.0, 0)
			st.scale = Vector3(0.95, 0.30, 2.85)
			root.add_child(st)
			_box(root, Vector3(8.5, 6.2, 34.0), Vector3(0, -4.0, 0), dark_hull if is_pirate else brass)
			_box(root, Vector3(8.8, 1.8, 22.0), Vector3(0, -3.6, 0), glow)
			_box(root, Vector3(26.0, 0.8, 14.0), Vector3(0, 14.0, bag_len * 0.36), crimson if is_pirate else brass)
			# Stern diesel/coal exhaust plume + sweeping bow dusk searchlight cone
			root.add_child(_make_exhaust_plume(Vector3(0.0, -2.5, 19.0), is_pirate))
			var bcone := CylinderMesh.new()
			bcone.top_radius = 0.75
			bcone.bottom_radius = 6.8
			bcone.height = 46.0
			bcone.radial_segments = 14
			bcone.cap_top = false
			bcone.cap_bottom = false
			var bmat := ShaderMaterial.new()
			bmat.shader = VOL_CONE_SHADER
			bmat.set_shader_parameter("beam_color", Color("#ff865c") if is_pirate else Color("#ffe096"))
			bmat.set_shader_parameter("intensity", 0.62)
			var beam := MeshInstance3D.new()
			beam.name = "WarshipSearchlightCone"
			beam.mesh = bcone
			beam.material_override = bmat
			beam.position = Vector3(0.0, -22.0, -24.0)
			beam.rotation = Vector3(0.45, 0.0, 0.0)
			beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(beam)
			# Slung Golden Cargo Pod suspended beneath the keel (snatchable with Harpoon!)
			cargo_pod = Node3D.new()
			cargo_pod.position = Vector3(0, -14.5, 0)
			root.add_child(cargo_pod)
			_box(cargo_pod, Vector3(0.4, 7.5, 0.4), Vector3(0, 3.8, 0), brass)
			_box(cargo_pod, Vector3(5.6, 4.4, 7.2), Vector3.ZERO, brass)
			_box(cargo_pod, Vector3(5.8, 1.4, 5.0), Vector3.ZERO, glow)

	if _npr != null:
		_npr.convert_subtree(root)
	return {"root": root, "cargo_pod": cargo_pod, "props": props}

func sync(combat: Combat, player_pos: Vector3, dt: float) -> void:
	var seen: Dictionary = {}
	for a in combat.actors:
		var aid := str(a["id"])
		seen[aid] = true
		if not _actor_nodes.has(aid):
			_actor_nodes[aid] = _build_actor(a)
		var v: Dictionary = _actor_nodes[aid]
		var root: Node3D = v["root"]
		root.visible = bool(a["alive"])
		if root.visible:
			root.position = a["pos"]
			root.rotation = Vector3(0.0, -float(a["yaw"]), 0.0)
			if v["cargo_pod"] != null:
				(v["cargo_pod"] as Node3D).visible = bool(a["cargo_intact"])
			var pr_arr: Array = v.get("props", [])
			for pr_n in pr_arr:
				if pr_n is Node3D and is_instance_valid(pr_n):
					(pr_n as Node3D).rotation.z += dt * 42.0

	for bi in range(_gpu_bursts.size() - 1, -1, -1):
		var gb: Dictionary = _gpu_bursts[bi]
		gb["ttl"] = float(gb["ttl"]) - dt
		if float(gb["ttl"]) <= 0.0:
			var bn: Node3D = gb["node"]
			if bn != null and is_instance_valid(bn):
				bn.queue_free()
			_gpu_bursts.remove_at(bi)

	# Render active golden & crimson tracer shells
	var player_tracer := _mat("tr_gold", Color("#ffd66b"), 0.3, 0.0, 2.2)
	var gunner_tracer := _mat("tr_cyan", Color("#6df2d6"), 0.3, 0.0, 2.0)
	var enemy_tracer := _mat("tr_red", Color("#ff4e38"), 0.3, 0.0, 2.2)
	for i in _proj_pool.size():
		var mi := _proj_pool[i]
		if i < combat.projectiles.size():
			var pr: Dictionary = combat.projectiles[i]
			var ppos: Vector3 = pr["pos"]
			var pvel: Vector3 = pr["vel"]
			mi.visible = true
			mi.position = ppos
			var pkind := str(pr["kind"])
			mi.material_override = player_tracer if pkind == "player_shell" else (gunner_tracer if pkind == "gunner_shell" else enemy_tracer)
			if pvel.length_squared() > 1.0:
				mi.look_at(ppos + pvel, Vector3.UP)
		else:
			mi.visible = false

	# Spawn fiery GPU smoke/ember bursts for explosions & flak pops; keep tiny hot core flashes
	var spark_m := _mat("fx_spark", Color("#ffbe54"), 0.4, 0.0, 2.5)
	var exp_m := _mat("fx_exp", Color("#ff6430"), 0.4, 0.0, 2.8)
	var flak_m := _mat("fx_flak", Color("#ffc052"), 0.4, 0.0, 2.6)
	for fx in combat.effects:
		if not bool(fx.get("_gpu_spawned", false)):
			fx["_gpu_spawned"] = true
			var fk := str(fx.get("kind", "spark"))
			if fk == "explosion" or fk == "flak":
				_spawn_gpu_burst(fx["pos"] as Vector3, fk)
	for i in _fx_pool.size():
		var fi := _fx_pool[i]
		if i < combat.effects.size():
			var fx: Dictionary = combat.effects[i]
			var fkind := str(fx["kind"])
			fi.visible = (fkind == "spark") or (float(fx["ttl"]) > 0.14)
			fi.position = fx["pos"]
			fi.material_override = exp_m if fkind == "explosion" else (flak_m if fkind == "flak" else spark_m)
			var base_s := 2.4 if fkind == "explosion" else (1.15 if fkind == "flak" else 1.8)
			fi.scale = Vector3.ONE * (base_s * clampf(float(fx["ttl"]) * 1.4, 0.25, 1.1))
		else:
			fi.visible = false

	# Render taut gleaming Brass Harpoon Tether Cable when latched onto a pirate or convoy!
	_harpoon_mesh.clear_surfaces()
	if not combat.harpoon_target_id.is_empty():
		var t: Dictionary = combat.actor_by_id(combat.harpoon_target_id)
		if not t.is_empty() and bool(t["alive"]):
			var p0 := player_pos
			var p1: Vector3 = t["pos"]
			var sag := clampf(p0.distance_to(p1) * 0.04, 1.0, 12.0)
			_harpoon_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
			for s in 11:
				var f := float(s) / 10.0
				_harpoon_mesh.surface_add_vertex(p0.lerp(p1, f) - Vector3.UP * (4.0 * sag * f * (1.0 - f)))
			_harpoon_mesh.surface_end()
