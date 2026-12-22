extends Node3D
## 3D visual presentation for Phase E6 (purely visual, zero physics collider traps):
## 1) Wayfarer Mobile Floating Outpost Barge + toggleable Modular Salvage Derrick & Truce Buoys
## 2) CSS Ironwake Brass Charter Twin-Hull Armored Dirigible cruising the 108 m Crown layer
## 3) Opt-in Guild Distress Raft & rising crimson-amber Parachute Distress Flare

const Palette = preload("res://game/palette.gd")
const Outpost = preload("res://game/outpost_charter.gd")
const OceanSwell = preload("res://game/ocean_swell.gd")

var world

# 1. Wayfarer Mobile Outpost Barge
var wayfarer_root := Node3D.new()
var derrick_assembly := Node3D.new()
var derrick_beacon := Node3D.new()
var wayfarer_wake := Node3D.new()
var wayfarer_sign: Label3D

# 2. CSS Ironwake Brass Charter Twin-Hull Dirigible
var convoy_root := Node3D.new()
var convoy_props: Array[Node3D] = []
var mail_hook_node := Node3D.new()
var convoy_sign: Label3D

# 3. Guild Acoustic Distress Raft & Parachute Flare
var sos_root := Node3D.new()
var sos_flare := Node3D.new()
var sos_sign: Label3D

func _ready() -> void:
	world = get_parent()
	_build_wayfarer()
	_build_convoy()
	_build_sos_raft()

func _build_wayfarer() -> void:
	wayfarer_root.name = "WayfarerMobileOutpost"
	add_child(wayfarer_root)

	# Linked twin-hull floating raft barge (old steam tug hull + timber repair pontoon + slipway finger!)
	world.box(wayfarer_root, Vector3(13.5, 1.5, 22.0), Vector3(-4.0, 0.55, 0.0), Color("#58463a"))
	world.box(wayfarer_root, Vector3(12.6, 0.30, 21.0), Vector3(-4.0, 1.38, 0.0), Color("#80634e"))
	# Linked forward slipway pontoon & mooring finger for player flying boats
	world.box(wayfarer_root, Vector3(4.2, 0.72, 16.5), Vector3(7.4, 0.38, 1.0), Color("#765a46"))
	world.box(wayfarer_root, Vector3(5.6, 0.30, 3.0), Vector3(3.4, 0.88, -5.5), Color("#6b513f"))
	world.box(wayfarer_root, Vector3(5.6, 0.30, 3.0), Vector3(3.4, 0.88, 6.2), Color("#6b513f"))

	# Cozy seafoam-and-cream workshop & bunkhouse cabin with warm amber windows
	world.box(wayfarer_root, Vector3(7.6, 4.4, 11.2), Vector3(-5.2, 3.6, -2.5), Palette.SAIL.darkened(0.05))
	world.box(wayfarer_root, Vector3(8.4, 0.55, 12.0), Vector3(-5.2, 6.0, -2.5), Color("#3d6b66"))
	world.box(wayfarer_root, Vector3(0.16, 1.6, 3.4), Vector3(-1.35, 3.8, -2.5), Palette.LANTERN, true)
	world.box(wayfarer_root, Vector3(3.2, 1.5, 0.16), Vector3(-5.2, 3.8, 3.15), Palette.LANTERN, true)
	# Brass steam funnel & pressurized Brim-Naphtha fuel tank
	world.barrel(wayfarer_root, 0.62, 0.78, 5.2, Vector3(-6.8, 7.6, -5.8), Color("#383d40"), 10)
	world.barrel(wayfarer_root, 0.72, 0.72, 0.65, Vector3(-6.8, 9.2, -5.8), Color("#d4a04a"), 10)
	var tank: MeshInstance3D = world.barrel(wayfarer_root, 1.35, 1.35, 6.8, Vector3(-4.2, 2.8, 6.8), Color("#b5643f"), 12)
	tank.rotation.z = PI * 0.5

	# Glowing Guild harbour lanterns + 4 yellow Slipway Truce marker buoys around the barge
	for lp in [Vector3(7.4, 3.8, -6.4), Vector3(7.4, 3.8, 8.2), Vector3(-1.0, 5.4, 3.2)]:
		var p: Vector3 = lp
		world.barrel(wayfarer_root, 0.14, 0.18, 3.2, Vector3(p.x, p.y - 1.6, p.z), Palette.INK, 6)
		world.box(wayfarer_root, Vector3(0.62, 0.68, 0.62), p, Palette.LANTERN, true)
	var barge_light := OmniLight3D.new()
	barge_light.light_color = Palette.LANTERN
	barge_light.light_energy = 2.6
	barge_light.omni_range = 42.0
	barge_light.position = Vector3(2.0, 6.5, 0.0)
	wayfarer_root.add_child(barge_light)

	for angle_i in 4:
		var ang := float(angle_i) * PI * 0.5 + 0.4
		var bpos := Vector3(cos(ang) * 38.0, 0.35, sin(ang) * 38.0)
		world.barrel(wayfarer_root, 0.65, 0.85, 1.1, bpos, Color("#e8b848"), 8)
		world.box(wayfarer_root, Vector3(0.42, 0.48, 0.42), bpos + Vector3(0.0, 1.25, 0.0), Palette.LANTERN, true)

	# Bow transit wake foam (visible only while Wayfarer is steaming between anchorages!)
	wayfarer_wake.position = Vector3(-4.0, 0.18, 13.5)
	wayfarer_root.add_child(wayfarer_wake)
	for side in [-1.0, 1.0]:
		var s: float = float(side)
		var strip: MeshInstance3D = world.box(wayfarer_wake, Vector3(1.1, 0.08, 14.0), Vector3(s * 5.2, 0.0, 4.0), Color("#def4ee"), true)
		strip.rotation.y = -s * 0.28
	wayfarer_wake.hide()

	# Upgradeable Modular Brass Salvage Derrick & rotating beacon crown (hidden until derrick_built == true!)
	derrick_assembly.name = "WayfarerSalvageDerrick"
	derrick_assembly.position = Vector3(1.8, 1.5, -6.0)
	wayfarer_root.add_child(derrick_assembly)
	world.box(derrick_assembly, Vector3(3.4, 2.2, 3.4), Vector3(0.0, 1.1, 0.0), Color("#464d4e"))
	# Tall brass lattice derrick mast & cantilevered salvage boom over the player slipway
	world.barrel(derrick_assembly, 0.34, 0.48, 12.5, Vector3(0.0, 7.6, 0.0), Color("#c9943d"), 8)
	var boom: MeshInstance3D = world.box(derrick_assembly, Vector3(11.5, 0.58, 0.62), Vector3(4.8, 12.6, 2.2), Color("#d8a449"))
	boom.rotation.z = 0.24
	boom.rotation.y = -0.35
	world.barrel(derrick_assembly, 0.08, 0.08, 6.2, Vector3(8.2, 10.6, 4.2), Palette.INK, 6)
	world.box(derrick_assembly, Vector3(0.95, 0.85, 0.95), Vector3(8.2, 7.4, 4.2), Color("#e66b45"), true)
	derrick_beacon.position = Vector3(0.0, 14.4, 0.0)
	derrick_assembly.add_child(derrick_beacon)
	world.box(derrick_beacon, Vector3(1.4, 1.1, 1.4), Vector3.ZERO, Palette.LANTERN, true)
	world.box(derrick_beacon, Vector3(3.8, 0.22, 0.22), Vector3(0.0, 0.85, 0.0), Color("#d8a449"))
	derrick_assembly.hide()

	wayfarer_sign = world.place_sign(Vector3.ZERO, "WAYFARER · MOBILE OUTPOST [F / Tab]")
	wayfarer_sign.pixel_size = 0.022
	wayfarer_sign.modulate = Color(Palette.LANTERN, 0.94)
	wayfarer_sign.hide()
	wayfarer_root.hide()

func _build_convoy() -> void:
	convoy_root.name = "CSSIronwakeConvoy"
	add_child(convoy_root)

	var ochre := Color("#c99442")
	var slate := Color("#455459")
	var brass := Color("#ddb052")

	# Twin parallel armored dirigible envelopes (signature Brass Charter silhouette!)
	for side in [-1.0, 1.0]:
		var s: float = float(side)
		var env := SphereMesh.new()
		env.radius = 1.0
		env.height = 2.0
		env.radial_segments = 20
		env.rings = 10
		var hull: MeshInstance3D = world.mesh(convoy_root, env, Vector3(s * 7.8, 3.2, 0.0), ochre)
		hull.scale = Vector3(4.9, 5.4, 24.5)
		# Slate armor dorsal & ventral bands
		var band: MeshInstance3D = world.box(convoy_root, Vector3(9.8, 1.25, 16.0), Vector3(s * 7.8, 3.2, 0.0), slate)
		band.scale = Vector3(1.02, 1.0, 1.0)
		# Brass Charter wax-seal stripe rings
		world.barrel(convoy_root, 5.1, 5.1, 1.4, Vector3(s * 7.8, 3.2, -9.5), brass, 14).rotation.x = PI * 0.5
		world.barrel(convoy_root, 5.1, 5.1, 1.4, Vector3(s * 7.8, 3.2, 9.5), brass, 14).rotation.x = PI * 0.5
		# Vertical & horizontal tail fins
		world.box(convoy_root, Vector3(0.45, 7.6, 8.2), Vector3(s * 7.8, 3.6, 20.5), slate)
		world.box(convoy_root, Vector3(5.2, 0.42, 7.2), Vector3(s * 10.6, 3.2, 20.5), ochre)

		# Outrigger radial pusher nacelle + spinning propeller hub
		world.box(convoy_root, Vector3(1.9, 1.6, 3.8), Vector3(s * 13.6, -1.8, 4.5), slate)
		var prop := Node3D.new()
		prop.position = Vector3(s * 13.6, -1.8, 6.7)
		convoy_root.add_child(prop)
		world.box(prop, Vector3(0.28, 4.2, 0.14), Vector3.ZERO, brass)
		world.box(prop, Vector3(4.2, 0.28, 0.14), Vector3.ZERO, brass)
		convoy_props.append(prop)

	# Central armored bridge truss & illuminated command gondola spanning between the twin hulls
	world.box(convoy_root, Vector3(17.0, 2.2, 14.0), Vector3(0.0, 0.2, 0.0), slate)
	world.box(convoy_root, Vector3(6.4, 3.8, 16.5), Vector3(0.0, -3.4, -2.0), slate.lightened(0.08))
	world.box(convoy_root, Vector3(6.6, 1.1, 10.5), Vector3(0.0, -3.2, -3.2), Palette.LANTERN, true)
	world.box(convoy_root, Vector3(1.8, 1.4, 1.8), Vector3(0.0, -5.8, -9.2), Palette.LANTERN, true)

	# Dangling crimson-gold Sky-Mail snatch line & mail bag astern (hides when mail is aboard/cooldown!)
	mail_hook_node.position = Vector3(0.0, -7.5, 14.0)
	convoy_root.add_child(mail_hook_node)
	world.barrel(mail_hook_node, 0.10, 0.10, 7.2, Vector3(0.0, 3.6, 0.0), brass, 6)
	world.box(mail_hook_node, Vector3(1.8, 2.2, 1.8), Vector3.ZERO, Palette.VERMILION)
	world.box(mail_hook_node, Vector3(2.2, 0.45, 2.2), Vector3(0.0, 0.2, 0.0), Palette.LANTERN, true)
	var hook_ring := TorusMesh.new()
	hook_ring.outer_radius = 6.2
	hook_ring.inner_radius = 5.6
	hook_ring.rings = 24
	hook_ring.ring_segments = 6
	var hmat := StandardMaterial3D.new()
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hmat.albedo_color = Color(Palette.LANTERN, 0.72)
	var hmesh := MeshInstance3D.new()
	hmesh.mesh = hook_ring
	hmesh.material_override = hmat
	hmesh.rotation.x = PI * 0.5
	hmesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mail_hook_node.add_child(hmesh)

	convoy_sign = world.place_sign(Vector3.ZERO, "CSS IRONWAKE · SKY-MAIL [F]")
	convoy_sign.pixel_size = 0.032
	convoy_sign.modulate = Color("#ffd57a", 0.94)

func _build_sos_raft() -> void:
	sos_root.name = "GuildDistressFlare"
	add_child(sos_root)

	# Bobbing bright orange & timber survival raft with waving aviator + beacon lamp
	world.box(sos_root, Vector3(4.6, 0.55, 6.2), Vector3(0.0, 0.22, 0.0), Color("#d96a38"))
	world.box(sos_root, Vector3(3.4, 0.20, 4.8), Vector3(0.0, 0.54, 0.0), Color("#7d5e48"))
	world.barrel(sos_root, 0.30, 0.36, 1.2, Vector3(0.0, 1.15, 0.0), Palette.SAIL, 8)
	world.barrel(sos_root, 0.24, 0.24, 0.42, Vector3(0.0, 1.95, 0.0), Color("#e5bc96"), 10)
	world.box(sos_root, Vector3(0.65, 0.72, 0.65), Vector3(1.5, 1.5, -2.0), Palette.LANTERN, true)

	# Tall rising crimson-amber parachute distress flare with wispy smoke puffs above the raft!
	sos_root.add_child(sos_flare)
	for pi in 5:
		var puff := SphereMesh.new()
		var pr := 0.85 + float(pi) * 0.22
		puff.radius = pr
		puff.height = pr * 1.6
		var p_off := Vector3(sin(float(pi) * 1.4) * 1.1, 6.5 + float(pi) * 3.8, cos(float(pi) * 1.1) * 0.9)
		world.mesh(sos_flare, puff, p_off, Color("#e8a88b").lerp(Palette.SAIL, float(pi) * 0.12))
	var orb := SphereMesh.new()
	orb.radius = 2.2
	orb.height = 4.4
	world.mesh(sos_flare, orb, Vector3(0.0, 25.5, 0.0), Color("#ff5b3a"), true)
	var chute := SphereMesh.new()
	chute.radius = 3.8
	chute.height = 2.6
	world.mesh(sos_flare, chute, Vector3(0.0, 30.8, 0.0), Palette.SAIL)
	var flare_light := OmniLight3D.new()
	flare_light.light_color = Color("#ff7e47")
	flare_light.light_energy = 4.2
	flare_light.omni_range = 75.0
	flare_light.position = Vector3(0.0, 26.0, 0.0)
	sos_flare.add_child(flare_light)

	sos_sign = world.place_sign(Vector3.ZERO, "SOS FLARE · DOWNED CREW [F]")
	sos_sign.pixel_size = 0.026
	sos_sign.modulate = Color("#ff9866", 0.96)
	sos_sign.hide()
	sos_root.hide()

func sync(outpost: Outpost, clock: float, dt: float) -> void:
	# 1. Wayfarer Mobile Outpost Barge
	wayfarer_root.visible = outpost.owned
	if outpost.owned:
		var wp := outpost.world_pos(clock)
		var swell := OceanSwell.sample(Vector2(wp.x, wp.z), clock)
		wayfarer_root.position = Vector3(wp.x, float(swell["height"]) * 0.45, wp.z)
		wayfarer_root.rotation = Vector3(float((swell["slope"] as Vector2).y) * 0.20, -outpost.world_yaw(clock), float((swell["slope"] as Vector2).x) * 0.22)
		wayfarer_wake.visible = outpost.in_transit(clock)
		derrick_assembly.visible = outpost.derrick_built
		if outpost.derrick_built:
			derrick_beacon.rotation.y += dt * 1.45
		wayfarer_sign.visible = not world.postcard
		wayfarer_sign.position = wp + Vector3.UP * (16.5 if outpost.derrick_built else 10.5)
		if outpost.in_transit(clock):
			wayfarer_sign.text = "WAYFARER · STEAMING TO %s (%ds)" % [Outpost.anchor_name(outpost.anchor_id).to_upper(), ceili(outpost.transit_remaining(clock))]
		else:
			wayfarer_sign.text = "WAYFARER · %s [F / Tab]" % Outpost.anchor_name(outpost.anchor_id).to_upper()
	else:
		wayfarer_sign.hide()

	# 2. CSS Ironwake Brass Charter Twin-Hull Armored Dirigible
	var cpose := Outpost.convoy_pose(clock)
	var cpos: Vector3 = cpose["pos"]
	var cyaw: float = float(cpose["yaw"])
	convoy_root.position = cpos
	convoy_root.rotation = Vector3(0.0, -cyaw, sin(clock * 0.45) * 0.035)
	for cp in convoy_props:
		cp.rotation.z += dt * 36.0
	var mail_ready := outpost.mail_available(clock)
	mail_hook_node.visible = mail_ready
	if mail_ready:
		mail_hook_node.rotation.z = sin(clock * 2.4) * 0.14
	convoy_sign.visible = not world.postcard
	convoy_sign.position = cpos + Vector3.UP * 14.5
	convoy_sign.text = "CSS IRONWAKE · SKY-MAIL [F]" if mail_ready else "CSS IRONWAKE · BRASS CHARTER"

	# 3. Opt-In Guild Distress Raft & Parachute Flare
	var sig_live := outpost.sos_stage == Outpost.SosStage.SIGNAL
	sos_root.visible = sig_live
	sos_sign.visible = sig_live and not world.postcard
	if sig_live:
		var spos: Vector3 = outpost.current_sos_site()["pos"]
		var ssw := OceanSwell.sample(Vector2(spos.x, spos.z), clock)
		sos_root.position = Vector3(spos.x, float(ssw["height"]) * 0.80, spos.z)
		sos_root.rotation.z = float((ssw["slope"] as Vector2).x) * 0.45
		sos_flare.position.y = sin(clock * 1.8) * 1.4
		sos_sign.position = spos + Vector3.UP * 36.0
