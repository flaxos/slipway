extends Node3D
## Milestone R5 · Living Archipelago Ambient Life & On-Foot NPC Crew Engine.
## Brings the grand world to life with:
##  - Circling white-winged coastal seagulls around Barnacle Jack's, Sunbreak Sandbar & Wren's
##  - Rising warm hearth chimney smoke from wooden pontoon homes & Solstice sky-cottages
##  - Bobbing coastal fishing skiffs anchored beside Sunbreak's yellow-sand beaches
##  - 4 Ambient Merchant Airships visibly sailing high trade lanes between the 4 Grand Regions
##  - Interactive On-Foot NPC Crew (Jack, Ada, Mara, Bram) standing on wooden pontoons,
##    Solstice Balloon Hub, and CSS Sovereign Dawn's moving 310 m flight deck!

const Biomes = preload("res://game/biomes.gd")
const Palette = preload("res://game/palette.gd")
const Leviathan = preload("res://game/leviathan_carrier.gd")
const Archipelago = preload("res://game/terrain/archipelago.gd")
const STEAM_PUFF_SHADER := preload("res://game/shaders/steam_puff.gdshader")

const ONFOOT_CREW := [
	{
		"id": "jack_dock",
		"speaker": "jack",
		"name": "Barnacle Jack",
		"surface": "pontoon",
		"pos": Vector3(-16.0, 1.05, 7.2),
		"yaw": 1.1,
		"coat": Color("#8b5a3c"),
		"hat": Color("#46595b"),
		"line": "Jack: Timber and hemp fetch double out at Caldera Hot Springs! Load the carrier hold [J] or rig a pulley line [I] off the sandbar.",
	},
	{
		"id": "ada_solstice",
		"speaker": "ada",
		"name": "Foreman Ada",
		"surface": "sky_hub",
		"pos": Vector3(2950.0, 290.0, -536.0),
		"yaw": 0.0,
		"coat": Color("#9c4f3d"),
		"hat": Color("#3c4b4a"),
		"line": "Ada: Solstice’s mineral steam cells pay 2.2× up at Highspire Citadel! Mind the Red-Pennant raiders if you cut west through Pirate Reef.",
	},
	{
		"id": "bram_carrier",
		"speaker": "bram",
		"name": "Gunner Bram",
		"surface": "carrier",
		"local_pos": Vector3(14.5, Leviathan.DECK_OFFSET_Y, -10.0),
		"yaw": -1.5,
		"coat": Color("#4a3628"),
		"hat": Color("#323840"),
		"line": "Bram: All four twin-brass deck sponsons are hot, Captain! Step beside any deck gun turret and press [F] to man it yourself, or [H] for Carrier Helm.",
	},
]

var _gulls: Array[Dictionary] = []
var _smoke_puffs: Array[Dictionary] = []
var hearth_smoke_gpu: Array[GPUParticles3D] = []
var _smoke_mat: ShaderMaterial
var _skiffs: Array[Dictionary] = []
var _traders: Array[Dictionary] = []
var _crew_nodes: Dictionary = {}
var _silk_mat_cream: ShaderMaterial
var _silk_mat_gold: ShaderMaterial
var _wood_mat: ShaderMaterial

func _ready() -> void:
	_build_shared_craft_materials()
	_build_seagulls()
	_build_chimney_smoke()
	_build_harbor_skiffs()
	_build_merchant_airships()
	_build_onfoot_crew()

static func make_timber_material(tint := Color("#7d5a3d"), plank_scale := 0.72) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/terrain/weathered_timber.gdshader")
	var rock_m := Archipelago.shared_rock_material()
	if rock_m is ShaderMaterial:
		var nor = (rock_m as ShaderMaterial).get_shader_parameter("rock_normal")
		var rgh = (rock_m as ShaderMaterial).get_shader_parameter("rock_roughness")
		if nor != null:
			m.set_shader_parameter("grain_normal", nor)
		if rgh != null:
			m.set_shader_parameter("grain_roughness", rgh)
	m.set_shader_parameter("wood_tint", Vector3(tint.r, tint.g, tint.b))
	m.set_shader_parameter("plank_scale", plank_scale)
	return m

static func make_silk_material(base := Color("#f5e8cc"), stripe := Color("#b84333"), accent := Color("#e39d3b"), stripe_mix := 0.0, warmth := 0.28) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/terrain/stitched_silk.gdshader")
	m.set_shader_parameter("silk_base", Vector3(base.r, base.g, base.b))
	m.set_shader_parameter("silk_stripe", Vector3(stripe.r, stripe.g, stripe.b))
	m.set_shader_parameter("silk_accent", Vector3(accent.r, accent.g, accent.b))
	m.set_shader_parameter("stripe_mix", stripe_mix)
	m.set_shader_parameter("inner_warmth", warmth)
	return m

func _build_shared_craft_materials() -> void:
	_wood_mat = make_timber_material(Color("#7a573a"), 0.76)
	_silk_mat_cream = make_silk_material(Color("#f4e8cd"), Color("#b84333"), Color("#e09b38"), 0.0, 0.25)
	_silk_mat_gold = make_silk_material(Color("#edd7a8"), Color("#2c6b78"), Color("#d69134"), 0.0, 0.22)

func _std_mat(col: Color, rough := 0.84, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m

func _build_seagulls() -> void:
	var white := _std_mat(Color("#f7f4ec"), 0.78)
	var wing_tip := _std_mat(Color("#36424a"), 0.82)
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(0.32, 0.22, 1.05)
	var wing_mesh := BoxMesh.new()
	wing_mesh.size = Vector3(1.15, 0.06, 0.36)

	var flocks := [
		{"center": Vector3(-36.0, 22.0, 12.0), "r": 42.0, "n": 6},
		{"center": Biomes.SUNBREAK_SANDBAR + Vector3(0.0, 26.0, 0.0), "r": 72.0, "n": 6},
		{"center": Vector3(110.0, 32.0, -340.0), "r": 55.0, "n": 5},
	]
	var seed_idx := 0
	for fl in flocks:
		var c: Vector3 = fl["center"]
		var r: float = float(fl["r"])
		var cnt: int = int(fl["n"])
		for i in cnt:
			var gull := Node3D.new()
			add_child(gull)
			var bm := MeshInstance3D.new()
			bm.mesh = body_mesh
			bm.material_override = white
			bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gull.add_child(bm)
			var wl := Node3D.new()
			wl.position = Vector3(-0.14, 0.04, 0.0)
			gull.add_child(wl)
			var wlm := MeshInstance3D.new()
			wlm.mesh = wing_mesh
			wlm.position = Vector3(-0.55, 0.0, 0.0)
			wlm.material_override = white if i % 2 == 0 else wing_tip
			wlm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wl.add_child(wlm)
			var wr := Node3D.new()
			wr.position = Vector3(0.14, 0.04, 0.0)
			gull.add_child(wr)
			var wrm := MeshInstance3D.new()
			wrm.mesh = wing_mesh
			wrm.position = Vector3(0.55, 0.0, 0.0)
			wrm.material_override = white if i % 2 == 0 else wing_tip
			wrm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wr.add_child(wrm)
			_gulls.append({
				"node": gull,
				"wl": wl,
				"wr": wr,
				"center": c + Vector3(0.0, float(i % 3) * 5.0, 0.0),
				"radius": r * (0.72 + float(i % 4) * 0.16),
				"speed": 0.24 + float(i % 3) * 0.06,
				"phase": float(seed_idx) * 1.15,
			})
			seed_idx += 1

func _build_chimney_smoke() -> void:
	_smoke_mat = ShaderMaterial.new()
	_smoke_mat.shader = STEAM_PUFF_SHADER
	_smoke_mat.render_priority = 1
	hearth_smoke_gpu.clear()
	_smoke_puffs.clear()

	var chimneys := [
		Vector3(-35.8, 7.6, 14.6),
		Vector3(-48.8, 7.6, 4.6),
		Vector3(-45.8, 7.6, 29.6),
		Biomes.SOLSTICE_HUB + Vector3(-34.0, 7.5, -32.0),
		Biomes.SOLSTICE_HUB + Vector3(22.0, 7.5, -32.0),
	]
	for ci in chimneys.size():
		var c_pos: Vector3 = chimneys[ci]
		var p := GPUParticles3D.new()
		p.name = "HearthChimneySmoke_%d" % ci
		p.position = c_pos
		p.amount = 22
		p.lifetime = 5.4
		p.preprocess = 3.2
		p.emitting = true
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_aabb = AABB(Vector3(-8.0, -2.0, -8.0), Vector3(20.0, 22.0, 20.0))
		var proc := ParticleProcessMaterial.new()
		proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		proc.emission_sphere_radius = 0.30
		proc.direction = Vector3(0.32, 1.0, -0.18).normalized()
		proc.spread = 16.0
		proc.initial_velocity_min = 1.4
		proc.initial_velocity_max = 2.4
		proc.gravity = Vector3(0.35, 0.20, -0.18)
		proc.scale_min = 0.72
		proc.scale_max = 1.25
		var sc := Curve.new()
		sc.add_point(Vector2(0.0, 0.45))
		sc.add_point(Vector2(0.5, 1.35))
		sc.add_point(Vector2(1.0, 2.30))
		var sct := CurveTexture.new()
		sct.curve = sc
		proc.scale_curve = sct
		var grad := Gradient.new()
		grad.set_color(0, Color(0.98, 0.93, 0.86, 0.0))
		grad.add_point(0.18, Color(0.96, 0.90, 0.84, 0.62))
		grad.add_point(0.68, Color(0.88, 0.86, 0.88, 0.36))
		grad.set_color(1, Color(0.86, 0.86, 0.90, 0.0))
		var gt := GradientTexture1D.new()
		gt.gradient = grad
		proc.color_ramp = gt
		p.process_material = proc
		var q := QuadMesh.new()
		q.size = Vector2(2.1, 2.1)
		q.material = _smoke_mat
		p.draw_pass_1 = q
		add_child(p)
		hearth_smoke_gpu.append(p)

func _build_harbor_skiffs() -> void:
	var kv = load("res://game/kit/kit_visuals.gd")
	var sail_m := _std_mat(Palette.PARCHMENT, 0.88)
	sail_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var red_m := _std_mat(Color("#b84333"), 0.80)
	var glow_m := _std_mat(Palette.AMBER_GLOW, 0.4, 1.4)
	var specs := [
		{"pos": Vector3(34.0, 0.2, 24.0), "yaw": 0.45},
		{"pos": Vector3(-56.0, 0.2, -4.0), "yaw": -0.82},
		{"pos": Biomes.SUNBREAK_SANDBAR + Vector3(-92.0, 0.2, 14.0), "yaw": 1.15},
		{"pos": Biomes.SUNBREAK_SANDBAR + Vector3(-76.0, 0.2, -42.0), "yaw": -0.40},
	]
	for idx in specs.size():
		var s: Dictionary = specs[idx]
		var boat := Node3D.new()
		boat.name = "CoastalFishingSkiff_%d" % idx
		boat.position = s["pos"]
		boat.rotation.y = float(s["yaw"])
		add_child(boat)
		var skiff_glb: Node3D = kv.build_hero_prop("fishing_skiff") if kv != null else null
		if skiff_glb != null:
			skiff_glb.name = "CoastalSkiffGLB"
			boat.add_child(skiff_glb)
		else:
			var hull := MeshInstance3D.new()
			var hb := BoxMesh.new()
			hb.size = Vector3(2.4, 1.0, 6.8)
			hull.mesh = hb
			hull.material_override = _wood_mat
			boat.add_child(hull)
			var trim := MeshInstance3D.new()
			var tb := BoxMesh.new()
			tb.size = Vector3(2.55, 0.25, 6.9)
			trim.mesh = tb
			trim.position = Vector3(0, 0.45, 0)
			trim.material_override = red_m
			boat.add_child(trim)
			var mast := MeshInstance3D.new()
			var mc := CylinderMesh.new()
			mc.top_radius = 0.08
			mc.bottom_radius = 0.12
			mc.height = 5.6
			mast.mesh = mc
			mast.position = Vector3(0, 3.0, -0.4)
			mast.material_override = _wood_mat
			boat.add_child(mast)
			var sail := MeshInstance3D.new()
			var sb := BoxMesh.new()
			sb.size = Vector3(0.08, 3.8, 2.8)
			sail.mesh = sb
			sail.position = Vector3(0.15, 3.4, 0.7)
			sail.rotation.y = 0.14
			sail.material_override = sail_m
			boat.add_child(sail)
			var lamp := MeshInstance3D.new()
			var lb := BoxMesh.new()
			lb.size = Vector3(0.32, 0.40, 0.32)
			lamp.mesh = lb
			lamp.position = Vector3(0, 1.2, -3.1)
			lamp.material_override = glow_m
			boat.add_child(lamp)
		_skiffs.append({"node": boat, "base_y": 0.2, "phase": float(idx) * 1.7})

func _build_merchant_airships() -> void:
	# 4 Living Merchant Trade Airships visibly cruising high sky-lanes across the 4 Grand Regions!
	var routes := [
		{"a": Vector3(120.0, 215.0, -280.0), "b": Vector3(2650.0, 260.0, -520.0), "spd": 0.0085, "mat": _silk_mat_cream},
		{"a": Vector3(2700.0, 330.0, -680.0), "b": Vector3(380.0, 390.0, -4250.0), "spd": 0.0068, "mat": _silk_mat_gold},
		{"a": Vector3(-1180.0, 235.0, -1350.0), "b": Vector3(-2850.0, 210.0, -720.0), "spd": 0.0092, "mat": _silk_mat_cream},
		{"a": Vector3(-260.0, 205.0, 360.0), "b": Vector3(1140.0, 220.0, -280.0), "spd": 0.0105, "mat": _silk_mat_gold},
	]
	var env_mesh := SphereMesh.new()
	env_mesh.radius = 12.0
	env_mesh.height = 24.0
	env_mesh.radial_segments = 18
	env_mesh.rings = 10
	var glow_m := _std_mat(Palette.AMBER_GLOW, 0.4, 1.5)
	var fin_m := _std_mat(Color("#a63c2d"), 0.80)

	for idx in routes.size():
		var r: Dictionary = routes[idx]
		var ship := Node3D.new()
		add_child(ship)
		var bag := MeshInstance3D.new()
		bag.mesh = env_mesh
		bag.material_override = r["mat"]
		bag.position = Vector3(0, 10.0, 0)
		bag.scale = Vector3(0.90, 0.90, 2.95)
		ship.add_child(bag)
		var gond := MeshInstance3D.new()
		var gb := BoxMesh.new()
		gb.size = Vector3(6.2, 4.4, 24.0)
		gond.mesh = gb
		gond.position = Vector3(0, -3.2, 0)
		gond.material_override = _wood_mat
		ship.add_child(gond)
		var win := MeshInstance3D.new()
		var wb := BoxMesh.new()
		wb.size = Vector3(6.5, 1.4, 16.0)
		win.mesh = wb
		win.position = Vector3(0, -2.8, 0)
		win.material_override = glow_m
		ship.add_child(win)
		var fin := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = Vector3(18.0, 0.5, 9.0)
		fin.mesh = fb
		fin.position = Vector3(0, 10.0, 24.0)
		fin.material_override = fin_m
		ship.add_child(fin)
		_traders.append({
			"node": ship,
			"a": r["a"],
			"b": r["b"],
			"spd": float(r["spd"]),
			"phase": float(idx) * 0.27,
		})

func _tint_iconic_crew(node: Node, coat_mat: Material, scarf_mat: Material) -> void:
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
		_tint_iconic_crew(c, coat_mat, scarf_mat)

func _build_onfoot_crew() -> void:
	var bv = load("res://game/bay/bay_visitors.gd")
	var av_tmpl: PackedScene = bv._get_aviator_template() if bv != null else null
	var skin := _std_mat(Color("#e4ba94"), 0.78)
	var pants := _std_mat(Color("#2a343d"), 0.86)
	var glow := _std_mat(Palette.BRASS_BRIGHT, 0.4, 1.2)
	var scarf_cols := [Color("#4ca8a0"), Color("#e8b24c"), Color("#c94232")]
	for ci in ONFOOT_CREW.size():
		var c: Dictionary = ONFOOT_CREW[ci]
		var cid := str(c["id"])
		var root := Node3D.new()
		root.name = "Crew_" + cid
		add_child(root)
		var coat_m := _std_mat(c["coat"], 0.66)
		var scarf_m := _std_mat(scarf_cols[ci % scarf_cols.size()], 0.78)
		var ap: AnimationPlayer = null
		if av_tmpl != null:
			var inst := av_tmpl.instantiate() as Node3D
			if inst != null:
				inst.name = "IconicCrewAviatorGLB"
				root.add_child(inst)
				_tint_iconic_crew(inst, coat_m, scarf_m)
				ap = bv._find_anim_player(inst)
				if ap != null:
					ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
					var clip := "Idle_Torch_Loop" if ci == 0 else "Idle_Loop"
					if not ap.has_animation(clip):
						clip = "Idle_Loop"
					if ap.has_animation(clip):
						var anim := ap.get_animation(clip)
						if anim != null:
							anim.loop_mode = Animation.LOOP_LINEAR
						ap.play(clip)
						ap.advance(float(ci) * 0.7)
		if root.get_child_count() == 0:
			var hat_m := _std_mat(c["hat"], 0.84)
			var torso := MeshInstance3D.new()
			var tb := BoxMesh.new()
			tb.size = Vector3(0.58, 0.76, 0.34)
			torso.mesh = tb
			torso.position = Vector3(0, 1.12, 0)
			torso.material_override = coat_m
			root.add_child(torso)
			var legs := MeshInstance3D.new()
			var lb := BoxMesh.new()
			lb.size = Vector3(0.46, 0.74, 0.28)
			legs.mesh = lb
			legs.position = Vector3(0, 0.37, 0)
			legs.material_override = pants
			root.add_child(legs)
			var head := MeshInstance3D.new()
			var hb := BoxMesh.new()
			hb.size = Vector3(0.36, 0.38, 0.36)
			head.mesh = hb
			head.position = Vector3(0, 1.68, 0)
			head.material_override = skin
			root.add_child(head)
			var hat := MeshInstance3D.new()
			var htb := BoxMesh.new()
			htb.size = Vector3(0.44, 0.20, 0.44)
			hat.mesh = htb
			hat.position = Vector3(0, 1.88, 0)
			hat.material_override = hat_m
			root.add_child(hat)
		# Subtle golden brass beacon diamond hovering gently above interactive crew
		var badge := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(0.24, 0.24, 0.24)
		badge.mesh = bb
		badge.position = Vector3(0, 2.45, 0)
		badge.rotation = Vector3(0.7, 0.7, 0.0)
		badge.material_override = glow
		root.add_child(badge)
		if c.has("pos"):
			root.position = c["pos"]
		root.rotation.y = float(c["yaw"])
		_crew_nodes[cid] = {"node": root, "spec": c, "badge": badge, "anim": ap}

func nearest_crew(pos: Vector3, max_dist := 7.5) -> Dictionary:
	var best: Dictionary = {}
	var best_d := max_dist
	for cid in _crew_nodes:
		var entry: Dictionary = _crew_nodes[cid]
		var n: Node3D = entry["node"]
		var d := pos.distance_to(n.position)
		if d < best_d:
			best_d = d
			best = entry["spec"]
	return best

func tick(clock: float, carrier = null, dt := 0.016) -> void:
	# Animate circling coastal seagulls with flapping wings
	for g in _gulls:
		var ang := clock * float(g["speed"]) + float(g["phase"])
		var c: Vector3 = g["center"]
		var r: float = float(g["radius"])
		var n: Node3D = g["node"]
		n.position = c + Vector3(cos(ang) * r, sin(ang * 2.0) * 2.4, sin(ang) * r)
		n.rotation.y = -ang
		var flap := sin(clock * 7.2 + float(g["phase"])) * 0.48
		(g["wl"] as Node3D).rotation.z = flap
		(g["wr"] as Node3D).rotation.z = -flap

	# Animate warm hearth chimney smoke drifting gently downwind
	for sp in _smoke_puffs:
		var frac := fposmod(clock * 0.22 + float(sp["phase"]), 1.0)
		var orig: Vector3 = sp["origin"]
		var mi: MeshInstance3D = sp["node"]
		mi.position = orig + Vector3(frac * 4.5 + sin(frac * 5.0) * 0.5, frac * 11.5, -frac * 2.2)
		var sc := 0.55 + frac * 1.85
		mi.scale = Vector3(sc, sc * 0.85, sc)

	# Animate bobbing coastal fishing skiffs
	for sk in _skiffs:
		var bn: Node3D = sk["node"]
		var ph: float = float(sk["phase"])
		bn.position.y = float(sk["base_y"]) + sin(clock * 1.45 + ph) * 0.14
		bn.rotation.z = sin(clock * 1.15 + ph) * 0.055

	# Animate 4 high-altitude Merchant Airships cruising ping-pong sky trade lanes!
	for tr in _traders:
		var ph := fposmod(clock * float(tr["spd"]) + float(tr["phase"]), 1.0)
		var ping := ph * 2.0 if ph < 0.5 else (2.0 - ph * 2.0)
		var pa: Vector3 = tr["a"]
		var pb: Vector3 = tr["b"]
		var pos := pa.lerp(pb, ping)
		var dir := (pb - pa) if ph < 0.5 else (pa - pb)
		var sn: Node3D = tr["node"]
		sn.position = pos + Vector3.UP * (sin(clock * 0.55 + float(tr["phase"]) * 8.0) * 2.2)
		sn.rotation.y = -atan2(dir.x, -dir.z)

	# Keep Bram locked aboard CSS Sovereign Dawn's moving flight deck + bob crew badges!
	for cid in _crew_nodes:
		var entry: Dictionary = _crew_nodes[cid]
		var spec: Dictionary = entry["spec"]
		var node: Node3D = entry["node"]
		var badge: Node3D = entry["badge"]
		if str(spec["surface"]) == "carrier" and carrier != null:
			node.position = carrier.local_to_world(spec["local_pos"])
			node.rotation.y = -float(carrier.yaw) + float(spec["yaw"])
		badge.position.y = 2.42 + sin(clock * 3.0) * 0.12
		badge.rotation.y = clock * 1.8
		var ap: AnimationPlayer = entry.get("anim", null) as AnimationPlayer
		if ap != null and is_instance_valid(ap):
			ap.advance(dt * 0.9)

func sync_atmosphere(day: float, gold: float, twi: float) -> void:
	if _smoke_mat != null:
		_smoke_mat.set_shader_parameter("daylight", day)
		_smoke_mat.set_shader_parameter("golden", gold)
		_smoke_mat.set_shader_parameter("twilight", twi)
