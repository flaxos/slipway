extends Node3D
## Milestone R6 · 3D Renderer for the Colossal 195 m Armored Pirate Sky-Dreadnought ("The Ironhook").
## Built with weathered timber deck, crimson-obsidian quilted stitched-silk twin lift balloons,
## prow brass ramming ironhook spike, swiveling dorsal twin flak battery, and glowing golden belly vault!

const Palette = preload("res://game/palette.gd")
const LivingWorld = preload("res://game/living_world.gd")
const SkyFortress = preload("res://game/sky_fortress.gd")
const STEAM_PUFF_SHADER := preload("res://game/shaders/steam_puff.gdshader")
const VOL_CONE_SHADER := preload("res://game/terrain/volumetric_cone.gdshader")

var _port_balloon: Node3D
var _stbd_balloon: Node3D
var _dorsal_flak: Node3D
var _flak_barrel: Node3D
var _vault_core: Node3D
var _pennant: Node3D
var _props: Array[Node3D] = []
var furnace_plumes: Array[GPUParticles3D] = []
var damage_fires: Dictionary = {}
var searchlights: Array[Node3D] = []
var _steam_mat: ShaderMaterial

func _ready() -> void:
	_build_dreadnought()

func _mat(col: Color, rough := 0.80, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m

func _box(parent: Node3D, sz: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, m: Material, segs := 14, rot := Vector3.ZERO) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _make_plume(local_pos: Vector3, count: int, life: float, quad_sz: float, is_fire: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.position = local_pos
	p.amount = count
	p.lifetime = life
	p.preprocess = life * 0.55 if not is_fire else 0.0
	p.emitting = not is_fire
	p.visible = not is_fire
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-24.0, -8.0, -24.0), Vector3(48.0, 48.0, 64.0))
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 2.6 if is_fire else 1.4
	proc.direction = Vector3(0.0, 0.85, 0.52).normalized()
	proc.spread = 28.0 if is_fire else 18.0
	proc.initial_velocity_min = 4.5
	proc.initial_velocity_max = 9.5 if is_fire else 7.2
	proc.gravity = Vector3(0.0, 1.8, 2.2)
	proc.scale_min = 0.85
	proc.scale_max = 1.55
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.50))
	sc.add_point(Vector2(0.42, 1.45))
	sc.add_point(Vector2(1.0, 2.55))
	var sct := CurveTexture.new()
	sct.curve = sc
	proc.scale_curve = sct
	var grad := Gradient.new()
	if is_fire:
		grad.set_color(0, Color(1.0, 0.72, 0.24, 0.94))
		grad.add_point(0.24, Color(0.96, 0.34, 0.14, 0.88))
		grad.add_point(0.58, Color(0.18, 0.16, 0.20, 0.72))
		grad.set_color(1, Color(0.16, 0.16, 0.18, 0.0))
	else:
		grad.set_color(0, Color(0.22, 0.18, 0.20, 0.0))
		grad.add_point(0.16, Color(0.20, 0.18, 0.22, 0.76))
		grad.add_point(0.60, Color(0.28, 0.24, 0.26, 0.48))
		grad.set_color(1, Color(0.32, 0.30, 0.34, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	proc.color_ramp = gt
	p.process_material = proc
	var q := QuadMesh.new()
	q.size = Vector2(quad_sz, quad_sz)
	q.material = _steam_mat
	p.draw_pass_1 = q
	return p

func _build_dreadnought() -> void:
	_steam_mat = ShaderMaterial.new()
	_steam_mat.shader = STEAM_PUFF_SHADER
	_steam_mat.render_priority = 1
	furnace_plumes.clear()
	damage_fires.clear()
	searchlights.clear()
	var iron := _mat(Color("#20242b"), 0.56, 0.52)
	var hull_dark := _mat(Color("#2d2224"), 0.70, 0.25)
	var brass := _mat(Palette.BRASS, 0.34, 0.72)
	var crimson := _mat(Color("#a82c24"), 0.76, 0.10)
	var furnace := _mat(Color("#ff6a28"), 0.35, 0.0, 2.4)
	var gold_vault := _mat(Color("#ffd66b"), 0.30, 0.50, 2.1)
	var deck_wood := LivingWorld.make_timber_material(Color("#5e3e2c"), 0.58)
	var silk_crimson := LivingWorld.make_silk_material(Color("#471b1c"), Color("#b83328"), Color("#d69134"), 0.42, 0.36)

	# 1) Massive 195 m Central Armored Ironclad Warship Hull & Weathered Timber Upper Deck
	_box(self, Vector3(34.0, 18.0, 152.0), Vector3(0.0, 0.0, 0.0), iron)
	_box(self, Vector3(36.0, 2.2, 146.0), Vector3(0.0, 9.8, 0.0), deck_wood)
	_box(self, Vector3(35.4, 3.2, 154.0), Vector3(0.0, -2.0, 0.0), brass)  # armored brass belt
	# Prow Brass Ramming Ironhook Spike & Bow Jaw!
	_cyl(self, 0.5, 9.5, 42.0, Vector3(0.0, -1.0, -94.0), iron, 8, Vector3(-PI * 0.5, 0.0, 0.0))
	_cyl(self, 0.2, 3.2, 26.0, Vector3(0.0, -2.5, -118.0), brass, 8, Vector3(-PI * 0.5, 0.0, 0.0))
	_box(self, Vector3(3.0, 12.0, 3.6), Vector3(0.0, -8.0, -116.0), brass, Vector3(0.4, 0.0, 0.0))
	# Glowing crimson furnace exhaust grates along both hull flanks
	for side in [-1.0, 1.0]:
		for z_f in [-44.0, -16.0, 12.0, 40.0]:
			_box(self, Vector3(1.2, 5.0, 16.0), Vector3(side * 17.4, -1.0, z_f), furnace)
		# Heavy armored vertical tail stabilizers
		_box(self, Vector3(1.4, 24.0, 34.0), Vector3(side * 24.0, 8.0, 68.0), crimson)
		_box(self, Vector3(1.8, 3.0, 36.0), Vector3(side * 24.0, 19.0, 68.0), brass)

	# 2) Twin Destructible 92 m Quilted Crimson-Obsidian Lift Balloons (Port & Starboard)
	var bag_mesh := SphereMesh.new()
	bag_mesh.radius = 22.0
	bag_mesh.height = 44.0
	bag_mesh.radial_segments = 20
	bag_mesh.rings = 12
	for side in [-1.0, 1.0]:
		var b_root := Node3D.new()
		b_root.position = Vector3(side * 34.0, 22.0, 0.0)
		add_child(b_root)
		var env := MeshInstance3D.new()
		env.mesh = bag_mesh
		env.material_override = silk_crimson
		env.scale = Vector3(0.76, 0.72, 2.95)
		b_root.add_child(env)
		for z_ring in [-38.0, -12.0, 14.0, 40.0]:
			_cyl(b_root, 17.2, 17.2, 1.6, Vector3(0.0, 0.0, z_ring), brass, 14, Vector3(PI * 0.5, 0.0, 0.0))
		# Diagonal steel mooring chains tethering balloon down to central hull
		for z_c in [-24.0, 24.0]:
			_cyl(b_root, 0.45, 0.45, 24.0, Vector3(-side * 9.0, -11.0, z_c), iron, 6, Vector3(0.0, 0.0, side * 0.55))
		if side < 0.0:
			_port_balloon = b_root
		else:
			_stbd_balloon = b_root

	# 3) Aft Riveted Pirate Admiral Bridge Citadel & Flapping Crimson Battle Pennant
	var bridge := Node3D.new()
	bridge.position = Vector3(0.0, 10.5, 36.0)
	add_child(bridge)
	_box(bridge, Vector3(18.0, 15.0, 26.0), Vector3(0.0, 7.5, 0.0), hull_dark)
	_box(bridge, Vector3(19.2, 1.8, 27.2), Vector3(0.0, 15.2, 0.0), brass)
	_box(bridge, Vector3(16.0, 3.2, 18.0), Vector3(0.0, 11.2, -5.0), furnace)
	_cyl(bridge, 0.7, 1.4, 18.0, Vector3(0.0, 23.0, 4.0), brass, 8)
	_pennant = Node3D.new()
	_pennant.position = Vector3(0.0, 29.0, 4.5)
	bridge.add_child(_pennant)
	_box(_pennant, Vector3(0.3, 4.2, 22.0), Vector3(0.0, 0.0, 11.0), crimson)

	# 3b) Twin Ironclad Coal-Furnace Stacks + Billowing Dark Coal Plumes & Sweeping Crimson Bow Searchlights!
	for sx in [-5.8, 5.8]:
		_cyl(bridge, 1.9, 2.4, 12.5, Vector3(sx, 19.0, 9.5), iron, 10)
		_cyl(bridge, 2.2, 2.2, 1.4, Vector3(sx, 25.0, 9.5), brass, 10)
		var cplume := _make_plume(Vector3(sx, 26.2, 9.5), 28, 4.2, 5.8, false)
		cplume.name = "IronhookFurnaceSmoke_%s" % ("R" if sx > 0.0 else "L")
		bridge.add_child(cplume)
		furnace_plumes.append(cplume)

		var sl := Node3D.new()
		sl.name = "IronhookSearchlight_%s" % ("R" if sx > 0.0 else "L")
		sl.position = Vector3(sx * 1.45, 16.5, -13.5)
		bridge.add_child(sl)
		_cyl(sl, 1.0, 1.2, 2.0, Vector3.ZERO, brass, 8, Vector3(PI * 0.5, 0.0, 0.0))
		_box(sl, Vector3(1.5, 1.5, 0.35), Vector3(0.0, 0.0, -1.1), furnace)
		var bcone := CylinderMesh.new()
		bcone.top_radius = 0.85
		bcone.bottom_radius = 10.5
		bcone.height = 68.0
		bcone.radial_segments = 14
		bcone.cap_top = false
		bcone.cap_bottom = false
		var bmat := ShaderMaterial.new()
		bmat.shader = VOL_CONE_SHADER
		bmat.set_shader_parameter("beam_color", Color("#ff7e52"))
		bmat.set_shader_parameter("intensity", 0.72)
		var bmi := MeshInstance3D.new()
		bmi.mesh = bcone
		bmi.material_override = bmat
		bmi.position = Vector3(0.0, -10.5, -33.5)
		bmi.rotation = Vector3(PI * 0.5 - 0.30, 0.0, 0.0)
		bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sl.add_child(bmi)
		searchlights.append(sl)

	# 3c) Live Subsystem Damage Fire & Black-Smoke Emitters (erupt when balloons/flak shattered!)
	for sid in SkyFortress.SUBSYSTEM_DEFS:
		var sp_l: Vector3 = SkyFortress.SUBSYSTEM_DEFS[sid]["local"]
		var dfire := _make_plume(sp_l + Vector3(0.0, -2.0, 0.0), 32, 3.2, 6.2, true)
		dfire.name = "DamageFire_" + str(sid)
		add_child(dfire)
		damage_fires[str(sid)] = dfire

	# 4) Destructible Dorsal Brass Twin-Flak Battery
	_dorsal_flak = Node3D.new()
	_dorsal_flak.position = Vector3(0.0, 11.0, -24.0)
	add_child(_dorsal_flak)
	_cyl(_dorsal_flak, 6.2, 7.5, 4.5, Vector3(0.0, 2.2, 0.0), iron, 10)
	_cyl(_dorsal_flak, 5.4, 6.0, 1.6, Vector3(0.0, 4.8, 0.0), brass, 10)
	_flak_barrel = Node3D.new()
	_flak_barrel.position = Vector3(0.0, 6.4, 0.0)
	_dorsal_flak.add_child(_flak_barrel)
	_box(_flak_barrel, Vector3(5.6, 3.2, 6.8), Vector3.ZERO, hull_dark)
	_cyl(_flak_barrel, 0.45, 0.58, 12.0, Vector3(-1.3, 0.4, -7.0), brass, 8, Vector3(PI * 0.5, 0.0, 0.0))
	_cyl(_flak_barrel, 0.45, 0.58, 12.0, Vector3(1.3, 0.4, -7.0), brass, 8, Vector3(PI * 0.5, 0.0, 0.0))
	_box(_flak_barrel, Vector3(1.6, 1.2, 1.6), Vector3(0.0, 2.0, 1.0), furnace)

	# 5) Armored Glowing Golden Belly Treasure Vault Core slung beneath hull!
	_vault_core = Node3D.new()
	_vault_core.position = SkyFortress.VAULT_LOCAL
	add_child(_vault_core)
	_box(_vault_core, Vector3(18.0, 10.0, 26.0), Vector3.ZERO, iron)
	_box(_vault_core, Vector3(19.2, 3.4, 22.0), Vector3.ZERO, gold_vault)
	_box(_vault_core, Vector3(19.6, 1.4, 27.0), Vector3(0.0, 4.8, 0.0), brass)

	# 6) 4 Spinning Bronze Stern Turbo-Propulsors
	for side in [-1.0, 1.0]:
		for y_p in [-4.0, 6.0]:
			var nac := Node3D.new()
			nac.position = Vector3(side * 22.0, y_p, 78.0)
			add_child(nac)
			_cyl(nac, 3.0, 2.6, 12.0, Vector3.ZERO, brass, 10, Vector3(PI * 0.5, 0.0, 0.0))
			var pr := Node3D.new()
			pr.position = Vector3(0.0, 0.0, 7.2)
			nac.add_child(pr)
			for b in 4:
				_box(pr, Vector3(0.95, 11.0, 0.3), Vector3.ZERO, iron, Vector3(0.0, 0.0, float(b) * PI * 0.25))
			_props.append(pr)

func sync_atmosphere(day: float, gold: float, twi: float) -> void:
	if _steam_mat != null:
		_steam_mat.set_shader_parameter("daylight", maxf(day, 0.44))
		_steam_mat.set_shader_parameter("golden", gold)
		_steam_mat.set_shader_parameter("twilight", twi)

func sync(fortress: SkyFortress, clock: float, dt: float, player_pos: Vector3) -> void:
	visible = fortress.boss_alive
	if not visible:
		return
	position = fortress.boss_pos
	rotation = Vector3(0.0, -fortress.boss_yaw, fortress.boss_roll)
	var port_ok: bool = float(fortress.sub_hp.get("port_balloon", 0.0)) > 0.0
	var stbd_ok: bool = float(fortress.sub_hp.get("stbd_balloon", 0.0)) > 0.0
	var flak_ok: bool = float(fortress.sub_hp.get("dorsal_flak", 0.0)) > 0.0
	_port_balloon.visible = port_ok
	_stbd_balloon.visible = stbd_ok
	_dorsal_flak.visible = flak_ok
	for sid in damage_fires:
		var df: GPUParticles3D = damage_fires[sid]
		if df != null and is_instance_valid(df):
			var broken: bool = float(fortress.sub_hp.get(sid, 0.0)) <= 0.0
			df.visible = broken
			df.emitting = broken
	if _dorsal_flak.visible:
		var local_pl: Vector3 = to_local(player_pos)
		_flak_barrel.rotation.y = atan2(-local_pl.x, -local_pl.z)
	for si in searchlights.size():
		var sl: Node3D = searchlights[si]
		if sl != null:
			sl.rotation.y = sin(clock * 0.85 + float(si) * 2.4) * 0.72
	if _pennant != null:
		_pennant.rotation.y = sin(clock * 5.2) * 0.22
	for pr in _props:
		pr.rotation.z += dt * 7.5
