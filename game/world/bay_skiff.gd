extends Node3D
## Playable utility Harbour Skiff moored beside First Light Wharf.
## Supports Sprint P1 seamless traversal (`dock -> boat -> plane -> deck`),
## swell-following buoyancy, brass outboard wake, and visible seated aviator helm.

const WorldSign = preload("res://game/rendering/world_sign.gd")
const LivingWorld = preload("res://game/living_world.gd")
const OceanSwell = preload("res://game/ocean_swell.gd")
const Palette = preload("res://game/palette.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")

const MAX_SPEED := 9.2
const SURGE_SPEED := 12.2
const REVERSE_SPEED := -3.4
const ACCEL := 7.8
const DRAG := 3.2
const TURN_RATE := 1.85
const BOARD_RANGE := 6.2

var pos := Vector3.ZERO
var yaw := 0.0
var speed := 0.0
var roll := 0.0
var pitch := 0.0
var seated := false
var cargo_count := 0
var has_regional_cargo := false
var last_contact_speed := 0.0

var seat_anchor: Node3D
var _hull_root: Node3D
var _cargo_crate_vis: Node3D
var _parcel_box_vis: Node3D
var _parcel_rope_vis: Node3D
var _parcel_timber_vis: Node3D
var _parcel_tag_lbl: Label3D
var _prop: Node3D
var _tiller: Node3D
var _lantern_light: OmniLight3D
var _wake_l: MeshInstance3D
var _wake_r: MeshInstance3D
var _prop_spin := 0.0
var _oar_l: Node3D
var _oar_r: Node3D
var _oar_phase := 0.0

func _ready() -> void:
	name = "HarbourSkiff"
	_build_visual()

func _std(col: Color, rough := 0.78, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m

func _box(parent: Node3D, sz: Vector3, p: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = m
	mi.position = p
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _cyl(parent: Node3D, rt: float, rb: float, h: float, p: Vector3, m: Material, sides := 10, rot := Vector3.ZERO) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	c.radial_segments = sides
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = m
	mi.position = p
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _build_visual() -> void:
	_hull_root = Node3D.new()
	add_child(_hull_root)

	var hull_wood: Material = LivingWorld.make_timber_material(Color("#6c4b34"), 0.72)
	var trim_wood: Material = LivingWorld.make_timber_material(Color("#473020"), 0.80)
	var tar_bilge := _std(Color("#241d19"), 0.86)
	var brass := _std(Palette.BRASS, 0.34, 0.74)
	var iron := _std(Color("#2c3238"), 0.55, 0.55)
	var rope := _std(Color("#8c7654"), 0.90)
	var lantern_glow := _std(Palette.AMBER_GLOW, 0.32, 0.0, 1.8)
	var canvas := _std(Color("#d8cbb0"), 0.90)

	# Clinker hull shell: sculpted flared beam tapering cleanly to prow (-Z) and square transom (+Z).
	var hull_mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stations := [
		{"z": -2.35, "w": 0.08, "y_keel": 0.10, "y_gun": 0.68},
		{"z": -1.55, "w": 0.58, "y_keel": -0.08, "y_gun": 0.58},
		{"z": -0.45, "w": 0.86, "y_keel": -0.14, "y_gun": 0.52},
		{"z": 0.85,  "w": 0.84, "y_keel": -0.12, "y_gun": 0.50},
		{"z": 2.10,  "w": 0.68, "y_keel": -0.06, "y_gun": 0.52},
	]
	var ring_pts: Array = []
	for s in stations:
		var z := float(s["z"])
		var w := float(s["w"])
		var yk := float(s["y_keel"])
		var yg := float(s["y_gun"])
		ring_pts.append([
			Vector3(-w, yg, z),
			Vector3(-w * 0.74, (yk + yg) * 0.42, z),
			Vector3(0.0, yk, z),
			Vector3(w * 0.74, (yk + yg) * 0.42, z),
			Vector3(w, yg, z),
		])
	for i in ring_pts.size() - 1:
		var r0: Array = ring_pts[i]
		var r1: Array = ring_pts[i + 1]
		for k in 4:
			var a: Vector3 = r0[k]
			var b: Vector3 = r0[k + 1]
			var c: Vector3 = r1[k + 1]
			var d: Vector3 = r1[k]
			st.add_vertex(a); st.add_vertex(d); st.add_vertex(b)
			st.add_vertex(b); st.add_vertex(d); st.add_vertex(c)
			# Inner plank skin so gunwales look hollow from top.
			st.add_vertex(a); st.add_vertex(b); st.add_vertex(d)
			st.add_vertex(b); st.add_vertex(c); st.add_vertex(d)
	# Transom board (+Z)
	var rt: Array = ring_pts[-1]
	for k in range(1, 4):
		st.add_vertex(rt[0]); st.add_vertex(rt[k]); st.add_vertex(rt[k + 1])
		st.add_vertex(rt[0]); st.add_vertex(rt[k + 1]); st.add_vertex(rt[k])
	st.generate_normals()
	hull_mesh = st.commit()
	var hull_mi := MeshInstance3D.new()
	hull_mi.name = "SkiffHull"
	hull_mi.mesh = hull_mesh
	hull_mi.material_override = hull_wood
	_hull_root.add_child(hull_mi)

	# Rub rails & recessed keel skeg tucked cleanly inside the swept bow
	_box(_hull_root, Vector3(0.09, 0.12, 3.1), Vector3(0, -0.11, 0.25), tar_bilge)
	_box(_hull_root, Vector3(1.42, 0.08, 0.14), Vector3(0, 0.54, 2.08), trim_wood)
	for side in [-1.0, 1.0]:
		_box(_hull_root, Vector3(0.08, 0.09, 2.8), Vector3(side * 0.85, 0.54, 0.25), trim_wood)

	# Bottom floorboards & 3 thwart benches
	_box(_hull_root, Vector3(0.95, 0.06, 3.1), Vector3(0, 0.04, 0.25), trim_wood)
	for z_b in [-0.75, 0.35, 1.45]:
		_box(_hull_root, Vector3(1.42, 0.07, 0.34), Vector3(0, 0.34, z_b), hull_wood)

	# Coiled rope & waterproof sailcloth supply roll near bow
	var coil := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.12
	tor.outer_radius = 0.26
	tor.rings = 14
	tor.ring_segments = 6
	coil.mesh = tor
	coil.material_override = rope
	coil.position = Vector3(-0.22, 0.12, -1.25)
	_hull_root.add_child(coil)
	_cyl(_hull_root, 0.16, 0.16, 0.65, Vector3(0.25, 0.22, -1.15), canvas, 8, Vector3(0, 0.3, PI * 0.5))

	# Bow post & warm amber harbour skiff lantern
	_cyl(_hull_root, 0.045, 0.055, 0.82, Vector3(0.0, 0.65, -2.02), trim_wood, 6)
	_box(_hull_root, Vector3(0.16, 0.22, 0.16), Vector3(0.0, 1.12, -2.02), lantern_glow)
	_box(_hull_root, Vector3(0.21, 0.05, 0.21), Vector3(0.0, 1.24, -2.02), brass)
	_lantern_light = OmniLight3D.new()
	_lantern_light.light_color = Palette.AMBER_GLOW
	_lantern_light.light_energy = 0.7
	_lantern_light.omni_range = 6.5
	_lantern_light.position = Vector3(0.0, 1.14, -2.02)
	_hull_root.add_child(_lantern_light)

	# Mounted oars ready on port & starboard oarlocks
	for side in [-1.0, 1.0]:
		var oar := Node3D.new()
		oar.position = Vector3(side * 0.82, 0.56, 0.28)
		_hull_root.add_child(oar)
		_cyl(oar, 0.024, 0.026, 2.25, Vector3(-side * 0.16, 0.0, 0.45), trim_wood, 6, Vector3(PI * 0.5, 0, side * 0.12))
		_box(oar, Vector3(0.16, 0.03, 0.52), Vector3(-side * 0.28, 0.0, 1.48), hull_wood)
		if side < 0.0:
			_oar_l = oar
		else:
			_oar_r = oar

	# Stern brass outboard motor + tiller handle
	_tiller = Node3D.new()
	_tiller.position = Vector3(0.0, 0.54, 2.12)
	_hull_root.add_child(_tiller)
	_cyl(_tiller, 0.14, 0.11, 0.34, Vector3(0, 0.18, 0.14), brass, 10)
	_cyl(_tiller, 0.04, 0.04, 0.72, Vector3(0, -0.26, 0.14), iron, 8)
	_cyl(_tiller, 0.022, 0.024, 0.72, Vector3(0, 0.22, -0.34), trim_wood, 6, Vector3(PI * 0.5 - 0.15, 0, 0))
	_prop = Node3D.new()
	_prop.position = Vector3(0, -0.52, 0.24)
	_tiller.add_child(_prop)
	_box(_prop, Vector3(0.28, 0.04, 0.08), Vector3.ZERO, brass)
	_box(_prop, Vector3(0.04, 0.28, 0.08), Vector3.ZERO, brass)

	# Aviator seated anchor (aft thwart bench facing prow -Z cleanly)
	seat_anchor = Node3D.new()
	seat_anchor.name = "SkiffSeatAnchor"
	seat_anchor.position = Vector3(0.0, 0.36, 1.28)
	_hull_root.add_child(seat_anchor)

	# Forward-thwart physical cargo parcel deck (Sprint 01: look over the side and see what you're risking!)
	_cargo_crate_vis = Node3D.new()
	_cargo_crate_vis.position = Vector3(0.0, 0.38, -0.58)
	_cargo_crate_vis.visible = false
	_hull_root.add_child(_cargo_crate_vis)
	# Sealed export / fittings crate (Blender hero GLB with brass straps & vermilion stencil seal)
	_parcel_box_vis = Node3D.new()
	_parcel_box_vis.name = "SkiffParcelCrate"
	_cargo_crate_vis.add_child(_parcel_box_vis)
	var parcel_glb := KitVisuals.build_hero_prop("sealed_parcel_crate")
	if parcel_glb != null:
		parcel_glb.scale = Vector3.ONE * 0.92
		_parcel_box_vis.add_child(parcel_glb)
	else:
		_box(_parcel_box_vis, Vector3(0.74, 0.56, 0.74), Vector3(0, 0.28, 0), hull_wood)
		_box(_parcel_box_vis, Vector3(0.80, 0.08, 0.80), Vector3(0, 0.54, 0), brass)
	# Coiled hemp barter rope bundle beside the crate
	_parcel_rope_vis = Node3D.new()
	_parcel_rope_vis.name = "SkiffRopeBundle"
	_parcel_rope_vis.position = Vector3(0.46, 0.14, 0.22)
	_parcel_rope_vis.visible = false
	_cargo_crate_vis.add_child(_parcel_rope_vis)
	for ri in 2:
		var rcoil := MeshInstance3D.new()
		var rtor := TorusMesh.new()
		rtor.inner_radius = 0.10
		rtor.outer_radius = 0.24
		rtor.rings = 12
		rtor.ring_segments = 6
		rcoil.mesh = rtor
		rcoil.material_override = rope
		rcoil.position = Vector3(0.0, float(ri) * 0.14, 0.0)
		_parcel_rope_vis.add_child(rcoil)
	# Washed driftwood log bundle with vermilion/cream yard bands (visible when hauling Jack's timber!)
	_parcel_timber_vis = Node3D.new()
	_parcel_timber_vis.name = "SkiffTimberBundle"
	_parcel_timber_vis.position = Vector3(-0.08, 0.18, 0.0)
	_parcel_timber_vis.visible = false
	_cargo_crate_vis.add_child(_parcel_timber_vis)
	var vermilion := _std(Color("#c44a32"), 0.70)
	for li in 4:
		var lx := -0.18 + float(li % 2) * 0.36
		var ly := 0.08 + float(li / 2) * 0.24
		_cyl(_parcel_timber_vis, 0.13, 0.14, 1.48, Vector3(lx, ly, 0.0), hull_wood if li % 2 == 0 else trim_wood, 8, Vector3(PI * 0.5, 0.0, 0.0))
	_box(_parcel_timber_vis, Vector3(0.76, 0.48, 0.09), Vector3(0.0, 0.20, -0.36), vermilion)
	_box(_parcel_timber_vis, Vector3(0.76, 0.48, 0.09), Vector3(0.0, 0.20, 0.36), vermilion)
	# Stencilled parcel tag readable right over the gunwale
	_parcel_tag_lbl = WorldSign.new()
	_parcel_tag_lbl.visibility_range_end = 32.0
	_parcel_tag_lbl.text = ""
	_parcel_tag_lbl.font_size = 32
	_parcel_tag_lbl.pixel_size = 0.0065
	_parcel_tag_lbl.modulate = Color("#ffe7b0")
	_parcel_tag_lbl.position = Vector3(0.0, 0.92, 0.0)
	_parcel_tag_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_cargo_crate_vis.add_child(_parcel_tag_lbl)

	# Crisp translucent foam V-wake trailing behind stern when motoring
	var wake_mat := _std(Color("#e8f5f0"), 0.9)
	wake_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wake_mat.albedo_color.a = 0.0
	_wake_l = _box(_hull_root, Vector3(0.16, 0.03, 2.6), Vector3(-0.75, 0.02, 3.1), wake_mat, Vector3(0, -0.24, 0))
	_wake_r = _box(_hull_root, Vector3(0.16, 0.03, 2.6), Vector3(0.75, 0.02, 3.1), wake_mat, Vector3(0, 0.24, 0))

func tick(dt: float, power: float, turn: float, surge: bool, stop_motion: Callable) -> void:
	var cap := SURGE_SPEED if (surge and power > 0.05) else MAX_SPEED
	var target_spd := 0.0
	if power > 0.05:
		target_spd = power * cap
	elif power < -0.05:
		target_spd = power * absf(REVERSE_SPEED)
	var rate := ACCEL if absf(target_spd) > absf(speed) else DRAG
	speed = move_toward(speed, target_spd, rate * dt)

	var steer_auth := clampf(0.35 + absf(speed) / MAX_SPEED * 0.85, 0.35, 1.2)
	var steer_dir := -1.0 if speed < -0.6 else 1.0
	yaw = wrapf(yaw + turn * TURN_RATE * steer_auth * steer_dir * dt, -PI, PI)

	last_contact_speed = 0.0
	var fwd := Vector3(sin(yaw), 0.0, -cos(yaw))
	var motion := fwd * speed * dt
	var cand := pos + motion
	if stop_motion.is_valid():
		var hit: Dictionary = stop_motion.call(pos, motion, yaw)
		if bool(hit.get("hit", false)):
			var push: Vector3 = hit.get("pos", pos)
			var n: Vector3 = hit.get("normal", Vector3.ZERO)
			var hn := Vector3(n.x, 0.0, n.z)
			var into := -(fwd * speed).dot(hn.normalized()) if hn.length_squared() > 0.0001 else absf(speed)
			last_contact_speed = maxf(0.0, into)
			pos.x = push.x
			pos.z = push.z
			# Keep glancing tangential velocity smoothly along curved shores/docks while arresting head-on beaching
			var v_tan := sqrt(maxf(0.0, speed * speed - into * into))
			var sign_s := 1.0 if speed >= 0.0 else -1.0
			speed = sign_s * minf(absf(speed), v_tan) * exp(-dt * 2.2)
			if absf(speed) < 0.25:
				speed = 0.0
		else:
			pos.x = cand.x
			pos.z = cand.z
	else:
		pos.x = cand.x
		pos.z = cand.z
	pos.y = 0.0

	var target_roll := clampf(-turn * 0.14 * (absf(speed) / MAX_SPEED), -0.18, 0.18)
	var target_pitch := clampf((speed / MAX_SPEED) * 0.06, -0.04, 0.08)
	roll = lerpf(roll, target_roll, 1.0 - exp(-dt * 6.0))
	pitch = lerpf(pitch, target_pitch, 1.0 - exp(-dt * 5.0))
	if _tiller != null:
		_tiller.rotation.y = lerpf(_tiller.rotation.y, -turn * 0.42, 1.0 - exp(-dt * 9.0))
	if absf(speed) > 0.3:
		_oar_phase += dt * (2.5 + absf(speed) * 0.45)

func sync_visual(clock: float, dt: float, dusk_mix := 0.4) -> void:
	var sw: Dictionary = OceanSwell.sample(Vector2(pos.x, pos.z), clock)
	var heave := float(sw["height"]) * 0.65
	var slope: Vector2 = sw["slope"]
	position = Vector3(pos.x, pos.y + heave, pos.z)
	rotation = Vector3(pitch + slope.y * 0.32, -yaw, roll + slope.x * 0.35)
	_prop_spin += dt * (4.0 + absf(speed) * 6.5 if seated else 0.0)
	if _prop != null:
		_prop.rotation.z = _prop_spin
	var wake_a := clampf((absf(speed) - 0.8) / MAX_SPEED, 0.0, 0.65)
	for wk in [_wake_l, _wake_r]:
		if wk != null and wk.material_override is StandardMaterial3D:
			var wm := wk.material_override as StandardMaterial3D
			wm.albedo_color.a = wake_a
			wk.visible = wake_a > 0.03
			wk.scale.z = 0.6 + wake_a * 1.4
	if _lantern_light != null:
		_lantern_light.light_energy = lerpf(0.25, 1.55, dusk_mix)
	for pair in [[_oar_l, 1.0], [_oar_r, -1.0]]:
		var oar: Node3D = pair[0]
		var s: float = pair[1]
		if oar == null:
			continue
		if seated and absf(speed) > 0.4:
			oar.rotation = Vector3(sin(_oar_phase) * 0.24, s * cos(_oar_phase) * 0.28, s * 0.14)
		else:
			oar.rotation = Vector3(0.0, 0.0, s * 0.08)
	if _cargo_crate_vis != null:
		_cargo_crate_vis.visible = cargo_count > 0 or has_regional_cargo

func sync_parcel_manifest(items: Dictionary, mark: String) -> void:
	has_regional_cargo = not items.is_empty()
	if _cargo_crate_vis == null:
		return
	var has_timber := int(items.get("driftwood", 0)) > 0 or int(items.get("planks", 0)) > 0
	var has_rope := int(items.get("rope", 0)) > 0 or int(items.get("hemp_fibre", 0)) > 0 or int(items.get("reinforced_cable", 0)) > 0
	var has_crate := cargo_count > 0 or int(items.get("fittings", 0)) > 0 or int(items.get("scrap", 0)) > 0 or int(items.get("brass", 0)) > 0 or int(items.get("caldera_silk", 0)) > 0 or int(items.get("volcanic_ore", 0)) > 0 or int(items.get("fuel_drums", 0)) > 0 or int(items.get("fish_baskets", 0)) > 0 or int(items.get("coal_coke", 0)) > 0 or int(items.get("ingot_metal", 0)) > 0 or int(items.get("gears", 0)) > 0 or int(items.get("shafts", 0)) > 0 or (items.is_empty() and has_regional_cargo)
	if _parcel_box_vis != null:
		_parcel_box_vis.visible = has_crate or (not has_timber and not has_rope and has_regional_cargo)
		_parcel_box_vis.position = Vector3(-0.18, 0.0, 0.0) if (has_rope and has_crate) else Vector3.ZERO
	if _parcel_rope_vis != null:
		_parcel_rope_vis.visible = has_rope
	if _parcel_timber_vis != null:
		_parcel_timber_vis.visible = has_timber
		_parcel_timber_vis.position = Vector3(-0.08, 0.46 if has_crate else 0.14, 0.0)
	if _parcel_tag_lbl != null:
		if items.is_empty():
			_parcel_tag_lbl.text = "WRECK SALVAGE x%d" % cargo_count if cargo_count > 0 else ""
		else:
			var parts: Array[String] = []
			for k in ["fittings", "rope", "driftwood", "planks", "caldera_silk", "volcanic_ore", "brass", "scrap", "coal_coke", "hemp_fibre", "ingot_metal", "gears", "shafts", "reinforced_cable", "fuel_drums", "fish_baskets"]:
				var q := int(items.get(k, 0))
				if q > 0:
					var nm := "Fitting" if (q == 1 and k == "fittings") else ("Plank" if (q == 1 and k == "planks") else ("Fuel Drum" if (q == 1 and k == "fuel_drums") else ("Fuel Drums" if k == "fuel_drums" else ("Fish Basket" if (q == 1 and k == "fish_baskets") else ("Fish Baskets" if k == "fish_baskets" else str(k).replace("_", " ").capitalize())))))
					parts.append("%d %s" % [q, nm])
			var hdr := "[%s]\n" % mark if not mark.is_empty() else ""
			_parcel_tag_lbl.text = "%s%s" % [hdr, " + ".join(parts)]
	_cargo_crate_vis.visible = cargo_count > 0 or has_regional_cargo

func snapshot() -> Dictionary:
	return {"x": pos.x, "z": pos.z, "yaw": yaw, "cargo": cargo_count}

func restore(d: Dictionary) -> void:
	pos = Vector3(float(d.get("x", pos.x)), 0.0, float(d.get("z", pos.z)))
	yaw = float(d.get("yaw", yaw))
	cargo_count = clampi(int(d.get("cargo", 0)), 0, 4)
	speed = 0.0
	roll = 0.0
	pitch = 0.0
