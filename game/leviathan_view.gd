extends Node3D
## 3D Colossal 310 m Carrier Airship (CSS Sovereign Dawn) with flat 176 x 32 m dorsal flight deck,
## twin armored-silk catamaran gasbags, starboard brass bridge island, 4 arrestor cables,
## 4 spinning turbo-propulsors, armored gun sponsons, glowing saloon portholes, and 2 slung escort skiffs.

const Leviathan = preload("res://game/leviathan_carrier.gd")
const Palette = preload("res://game/palette.gd")

var _mats: Dictionary = {}
var _propulsors: Array[Node3D] = []
var _radar: Node3D
var _stern_lamps: Array[StandardMaterial3D] = []
var _gun_turrets: Array[Node3D] = []

func _ready() -> void:
	_build_carrier()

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

func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material, sides := 12, rot := Vector3.ZERO) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bot_r
	c.height = h
	c.radial_segments = sides
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _build_carrier() -> void:
	var hull_iron := _mat("lev_iron", Color("#2a323c"), 0.55, 0.55)
	var hull_slate := _mat("lev_slate", Color("#3f4b56"), 0.65, 0.35)
	var deck_wood := _mat("lev_deck", Color("#5c4432"), 0.84)
	var brass := _mat("lev_brass", Palette.BRASS, 0.36, 0.68)
	var bag_ivory := _mat("lev_bag", Color("#e8dcc0"), 0.76)
	var bag_crimson := _mat("lev_crimson", Color("#a63c2d"), 0.78)
	var cream := _mat("lev_paint", Palette.PARCHMENT, 0.86)
	var glow_amber := _mat("lev_amber", Palette.AMBER_GLOW, 0.35, 0.0, 1.65)
	var glow_green := _mat("lev_green", Color("#54f0b0"), 0.35, 0.0, 1.55)

	# 1) Twin Colossal 310 m Catamaran Lift Envelopes flanking the central Flight Deck (zero overhead obstruction!)
	var env_mesh := SphereMesh.new()
	env_mesh.radius = 24.0
	env_mesh.height = 48.0
	env_mesh.radial_segments = 24
	env_mesh.rings = 14
	for side in [-1.0, 1.0]:
		var x_bag: float = float(side) * 34.0
		var bag := MeshInstance3D.new()
		bag.mesh = env_mesh
		bag.material_override = bag_ivory
		bag.position = Vector3(x_bag, 4.0, 0.0)
		bag.scale = Vector3(0.95, 0.92, 6.45)  # 310 m full bow-to-stern length!
		add_child(bag)
		# Crimson Charter trim stripe + brass nose cone & stern fins
		var stripe := MeshInstance3D.new()
		stripe.mesh = env_mesh
		stripe.material_override = bag_crimson
		stripe.position = Vector3(x_bag, 4.0, 0.0)
		stripe.scale = Vector3(0.98, 0.24, 6.20)
		add_child(stripe)
		_cyl(self, 0.6, 5.2, 16.0, Vector3(x_bag, 4.0, -154.0), brass, 10, Vector3(-PI * 0.5, 0, 0))
		_box(self, Vector3(22.0, 1.2, 34.0), Vector3(x_bag + side * 14.0, 4.0, 122.0), bag_crimson)
		_box(self, Vector3(1.2, 30.0, 34.0), Vector3(x_bag, 20.0, 122.0), bag_crimson)
		# Riveted brass hull girdle ribs along both colossal hulls
		for z_rib in [-95.0, -45.0, 5.0, 55.0, 100.0]:
			var rib := TorusMesh.new()
			rib.inner_radius = 21.5
			rib.outer_radius = 23.6
			rib.rings = 20
			rib.ring_segments = 6
			var rm := MeshInstance3D.new()
			rm.mesh = rib
			rm.material_override = brass
			rm.position = Vector3(x_bag, 4.0, z_rib)
			rm.rotation.x = PI * 0.5
			add_child(rm)

	# 2) Central Armored Keel, Twin-Deck Saloon Hull & Underslung Hangar Belly
	_box(self, Vector3(44.0, 22.0, 188.0), Vector3(0, 8.0, 0.0), hull_iron)
	_box(self, Vector3(34.0, 12.0, 148.0), Vector3(0, -9.0, -4.0), hull_slate)
	# Warm glowing saloon porthole strips along both flanks
	for side in [-1.0, 1.0]:
		for i in 10:
			_box(self, Vector3(0.4, 2.2, 5.8), Vector3(side * 17.2, -8.5, -58.0 + float(i) * 13.0), glow_amber)

	# 3) REAL FLAT LANDABLE 176 x 33 m DORSAL FLIGHT DECK (y = DECK_OFFSET_Y = +24.0!)
	var dy := Leviathan.DECK_OFFSET_Y
	_box(self, Vector3(34.0, 2.4, 180.0), Vector3(0.0, dy - 1.2, 0.0), deck_wood)
	_box(self, Vector3(38.0, 1.6, 184.0), Vector3(0.0, dy - 2.6, 0.0), hull_iron)
	# Crisp centerline runway dashes & bow launch chevron
	for i in 10:
		_box(self, Vector3(1.1, 0.12, 9.5), Vector3(0.0, dy + 0.08, -76.0 + float(i) * 16.5), cream)
	# 4 Brass & Steel Arrestor Cables stretched across the aft landing zone!
	for z_wire in [28.0, 42.0, 56.0, 70.0]:
		_box(self, Vector3(30.0, 0.24, 0.35), Vector3(0.0, dy + 0.16, z_wire), brass)
	# Glowing Runway Edge Beacons & Stern Approach Meatball Lamps
	for z_l in [-82.0, -54.0, -26.0, 2.0, 30.0, 58.0, 84.0]:
		for side in [-1.0, 1.0]:
			_box(self, Vector3(0.85, 0.95, 0.85), Vector3(side * 16.2, dy + 0.75, z_l), glow_amber if z_l < 65.0 else glow_green)
	for x_s in [-11.0, -5.5, 0.0, 5.5, 11.0]:
		var sm := glow_green.duplicate() as StandardMaterial3D
		_stern_lamps.append(sm)
		_box(self, Vector3(1.4, 1.4, 0.8), Vector3(x_s, dy - 0.4, 91.5), sm)

	# 4) Offset Starboard Brass Bridge Island Tower (completely clear of the 33 m flight deck!)
	var island := Node3D.new()
	island.position = Vector3(24.5, dy, -12.0)
	add_child(island)
	_box(island, Vector3(11.0, 16.0, 32.0), Vector3(0, 8.0, 0), hull_slate)
	_box(island, Vector3(13.0, 6.0, 18.0), Vector3(-0.5, 18.0, -4.0), brass)
	_box(island, Vector3(13.4, 2.6, 14.0), Vector3(-0.5, 18.2, -5.0), glow_amber)  # glowing bridge windows
	_cyl(island, 0.8, 1.8, 18.0, Vector3(0, 29.0, 2.0), brass, 8)
	_radar = Node3D.new()
	_radar.position = Vector3(0, 38.5, 2.0)
	island.add_child(_radar)
	_box(_radar, Vector3(12.0, 1.6, 0.6), Vector3.ZERO, brass)
	_box(_radar, Vector3(1.2, 1.4, 1.2), Vector3(0, 1.6, 0), glow_amber)

	# 5) 4 Giant Spinning Brass Turbo-Propulsor Nacelles + 4 Armored Deck Gun Sponsons
	for side in [-1.0, 1.0]:
		for z_eng in [-36.0, 52.0]:
			var nac := Node3D.new()
			nac.position = Vector3(side * 58.0, 2.0, z_eng)
			add_child(nac)
			_box(nac, Vector3(14.0, 2.4, 5.2), Vector3(-side * 8.0, 0, 0), hull_iron)
			_cyl(nac, 4.2, 3.6, 18.0, Vector3.ZERO, brass, 12, Vector3(PI * 0.5, 0, 0))
			var prop := Node3D.new()
			prop.position = Vector3(0, 0, 10.2)
			nac.add_child(prop)
			for b in 4:
				_box(prop, Vector3(1.2, 13.5, 0.35), Vector3.ZERO, hull_iron, Vector3(0, 0, float(b) * PI * 0.25))
			_propulsors.append(prop)
		# Armored Deck Gun Sponsons (2 bow, 2 stern — ready for R4 deck gunners!)
		for z_gun in [-68.0, 66.0]:
			var sponson := Node3D.new()
			sponson.position = Vector3(side * 20.5, dy + 1.2, z_gun)
			add_child(sponson)
			_cyl(sponson, 3.2, 3.8, 2.6, Vector3.ZERO, brass, 10)
			var turret := Node3D.new()
			turret.position = Vector3(0, 1.8, 0)
			sponson.add_child(turret)
			_box(turret, Vector3(3.2, 2.0, 4.0), Vector3.ZERO, hull_iron)
			_cyl(turret, 0.32, 0.40, 7.5, Vector3(-0.7, 0.2, -4.5), brass, 8, Vector3(PI * 0.5, 0, 0))
			_cyl(turret, 0.32, 0.40, 7.5, Vector3(0.7, 0.2, -4.5), brass, 8, Vector3(PI * 0.5, 0, 0))
			_gun_turrets.append(turret)

	# 6) Two Docked Escort Skiffs slung visibly under the carrier's starboard & port booms!
	for side in [-1.0, 1.0]:
		var skiff := Node3D.new()
		skiff.position = Vector3(side * 28.0, -14.0, 12.0)
		add_child(skiff)
		_box(skiff, Vector3(3.2, 1.8, 12.0), Vector3.ZERO, bag_crimson)
		_box(skiff, Vector3(15.0, 0.32, 2.4), Vector3(0, 0.9, -0.5), cream)
		_box(skiff, Vector3(4.8, 0.26, 1.2), Vector3(0, 0.8, 5.2), bag_crimson)

func sync(carrier: Leviathan, clock: float, dt: float) -> void:
	position = carrier.pos
	rotation = Vector3(0.0, -carrier.yaw, 0.0)
	var spin := dt * (4.5 + absf(carrier.speed) * 0.65)
	for p in _propulsors:
		p.rotation.z += spin
	if _radar != null:
		_radar.rotation.y += dt * 1.6
	for idx in _stern_lamps.size():
		var pulse := 0.85 + 0.75 * sin(clock * 4.2 - float(idx) * 0.7)
		_stern_lamps[idx].emission_energy_multiplier = pulse
	for idx in _gun_turrets.size():
		_gun_turrets[idx].rotation.y = sin(clock * 0.5 + float(idx) * 1.4) * 0.45
