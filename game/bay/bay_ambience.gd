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

var weld_arcs: Array[Dictionary] = []
var steam_plumes: Array[Dictionary] = []
var lantern_festoons: Array[Node3D] = []
var dirigible_node: Node3D
var dirigible_props: Array[Node3D] = []
var dirigible_pos := FirstLightBay.CENTER + Vector3(0.0, 96.0, -210.0)

var _fx_root: Node3D
var _zeppelin_root: Node3D
var _npr = null
var _arc_mat: StandardMaterial3D
var _spark_mat: StandardMaterial3D
var _steam_mat: StandardMaterial3D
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

	_arc_mat = _emissive(Color("#7ff8ff"), 3.4)
	_spark_mat = _emissive(Color("#54e6ff"), 2.8)
	_steam_mat = _std(Color("#f4eee4", 0.86), 0.92)
	_lantern_mat = _emissive(Color("#ffbc54"), 2.2)
	_rope_mat = _std(Color("#5c4432"), 0.9)

	_build_courier_dirigible()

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
	var hull_m := _std(Color("#cfd8df"), 0.42, 0.35)
	var rib_m := _std(Color("#8c99a6"), 0.48, 0.50)
	var brass_m := _std(Palette.BRASS, 0.34, 0.65)
	var gondola_m := _std(Color("#473528"), 0.78)
	var lamp_m := _emissive(Color("#ffc466"), 2.2)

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
	for hz in [-24.0, 16.0]:
		var line := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.09
		lm.bottom_radius = 0.09
		lm.height = 38.0
		lm.radial_segments = 5
		line.mesh = lm
		line.material_override = _rope_mat
		line.position = Vector3(0, -34.0, hz)
		line.rotation = Vector3(0.14, 0.0, 0.06)
		dirigible_node.add_child(line)
	var beam_m := StandardMaterial3D.new()
	beam_m.albedo_color = Color("#ffd584", 0.16)
	beam_m.emission_enabled = true
	beam_m.emission = Color("#ffc45c")
	beam_m.emission_energy_multiplier = 1.4
	beam_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for bz in [-16.0, 8.0]:
		var beam := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.7
		cm.bottom_radius = 6.2
		cm.height = 46.0
		cm.radial_segments = 12
		beam.mesh = cm
		beam.material_override = beam_m
		beam.position = Vector3(0.0, -37.0, bz)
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

	# 1. Wreck Field thermal/boiler drifting steam plume (Beat 1 Reef Salvage atmosphere)
	_spawn_steam_stack(WreckField.WRECK_CENTER + Vector3(-5.0, 4.2, 2.0), 1.35)

	var lamp_positions: Array[Vector3] = []
	if bay_builder != null:
		for rec in bay_builder.placed:
			var kid := str(rec["kit_id"])
			var p: Vector3 = rec["pos"]
			var rot := float(rec.get("yaw", 0.0))
			if kid in ["workbench_shed", "brass_slip_winch"]:
				_spawn_weld_arc(p + Vector3(0.4, 1.35, -0.3))
				_spawn_steam_stack(p + Vector3(1.25, 2.8, -0.9), 0.78)
			elif kid == "fuel_pump_dock":
				_spawn_steam_stack(p + Vector3(-0.7, 2.1, -0.7), 0.65)
			if kid in ["tavern_hall", "covered_pier", "crew_bunkhouse", "workbench_shed", "watch_lantern_shack"]:
				lamp_positions.append(p + Vector3(0.0, 2.9, 0.0))
				if _allow_lights and kid in ["tavern_hall", "workbench_shed", "covered_pier"]:
					var gl := OmniLight3D.new()
					gl.position = p + Vector3(0.0, 2.5, -1.2)
					gl.light_color = Color("#ffba5c")
					gl.light_energy = 1.9
					gl.omni_range = 16.0
					_fx_root.add_child(gl)

	# 2. Warm Amber String-Lantern Festoons connecting bustling Tier 1-2 waterfront docks & tavern!
	var tier := str(save.tier) if save != null else "derelict_cove"
	if tier != "derelict_cove":
		var wharf_a := FirstLightBay.CENTER + Vector3(-1.95, FirstLightBay.DECK_Y + 3.0, 12.0)
		var wharf_b := FirstLightBay.CENTER + Vector3(1.95, FirstLightBay.DECK_Y + 3.0, 22.0)
		var wharf_c := FirstLightBay.CENTER + Vector3(-1.95, FirstLightBay.DECK_Y + 3.0, 34.0)
		_spawn_festoon(wharf_a, wharf_b)
		_spawn_festoon(wharf_b, wharf_c)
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
	var light: OmniLight3D = null
	if _allow_lights:
		light = OmniLight3D.new()
		light.light_color = Color("#5ceeff")
		light.light_energy = 2.6
		light.omni_range = 13.0
		n.add_child(light)
	weld_arcs.append({"node": n, "core": core, "sparks": sparks, "light": light, "phase": float(weld_arcs.size()) * 1.3})

func _spawn_steam_stack(origin: Vector3, scale_s := 1.0) -> void:
	var puffs: Array[MeshInstance3D] = []
	var pm := SphereMesh.new()
	pm.radius = 0.55 * scale_s
	pm.height = 0.95 * scale_s
	pm.radial_segments = 10
	pm.rings = 6
	for pi in 6:
		var m := MeshInstance3D.new()
		m.mesh = pm
		m.material_override = _steam_mat
		m.position = origin + Vector3(0.0, float(pi) * 0.85 * scale_s, 0.0)
		_fx_root.add_child(m)
		puffs.append(m)
	steam_plumes.append({"origin": origin, "puffs": puffs, "scale": scale_s, "seed": float(steam_plumes.size()) * 0.9})

func _spawn_festoon(a: Vector3, b: Vector3) -> void:
	var f := Node3D.new()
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
		w.position = (p0 + p1) * 0.5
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
			bulb.position = p0 - Vector3.UP * 0.16
			f.add_child(bulb)
	lantern_festoons.append(f)

func weld_intensity(clock: float) -> float:
	if weld_arcs.is_empty():
		return 0.0
	var burst := fposmod(clock * 0.72, 2.2)
	return clampf(1.0 - absf(burst - 0.55) * 2.2, 0.0, 1.0)

func step(dt: float, clock: float, bay_node, skiff_node) -> void:
	# 1. Overhead silver courier dirigible drifting majestically over First Light cliffs
	var z_ang := clock * 0.032
	dirigible_pos = FirstLightBay.CENTER + Vector3(sin(z_ang) * 165.0, 88.0 + sin(clock * 0.35) * 2.2, -195.0 + cos(z_ang) * 55.0)
	if dirigible_node != null:
		dirigible_node.position = dirigible_pos
		dirigible_node.rotation = Vector3(0.0, -z_ang + PI * 0.5, sin(clock * 0.4) * 0.025)
	for pr in dirigible_props:
		pr.rotation.z += dt * 16.0

	# 2. Bright blue welding spark showers on Drydock Workbenches & Winches
	var wi := weld_intensity(clock)
	for wa in weld_arcs:
		var pulse := fmod(wi + float(wa["phase"]), 1.0)
		var burning := wi > 0.18
		var core: MeshInstance3D = wa["core"]
		core.visible = burning
		core.scale = Vector3.ONE * (0.7 + 0.8 * sin(clock * 46.0))
		var light: OmniLight3D = wa.get("light")
		if light != null:
			light.light_energy = (2.8 + 1.8 * sin(clock * 54.0)) if burning else 0.0
		var sparks: Array = wa["sparks"]
		for si in sparks.size():
			var sp: MeshInstance3D = sparks[si]
			sp.visible = burning
			if burning:
				var st := fmod(clock * 2.9 + float(si) * 0.13, 1.0)
				var ang := float(si) * 0.78 + float(wa["phase"])
				sp.position = Vector3(cos(ang) * st * 1.45, 0.45 * sin(st * PI) - st * st * 0.7, sin(ang) * st * 1.45)

	# 3. Drifting white copper-boiler steam plumes
	for sp in steam_plumes:
		var orig: Vector3 = sp["origin"]
		var sc: float = sp["scale"]
		var puffs: Array = sp["puffs"]
		for pi in puffs.size():
			var pm: MeshInstance3D = puffs[pi]
			var u := fmod(clock * 0.34 + float(pi) / float(puffs.size()) + float(sp["seed"]) * 0.2, 1.0)
			pm.position = orig + Vector3(u * 3.8 * sc, u * 5.2 * sc, -u * 2.1 * sc)
			var sz := (0.45 + u * 1.35) * (1.0 - maxf(0.0, u - 0.7) * 2.4)
			pm.scale = Vector3.ONE * maxf(0.08, sz)

	# 4. Subtle visual pontoon / moored dory swell bob (Tier 1+ living cove feel!)
	if bay_node != null and bay_node.get("_tier1_group") != null:
		var t1: Node3D = bay_node._tier1_group
		if t1.visible:
			t1.position.y = sin(clock * 1.7) * 0.06
			t1.rotation.z = cos(clock * 1.4) * 0.025
