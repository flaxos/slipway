extends Node3D
## 3D Colossal 310 m Carrier Airship (CSS Sovereign Dawn) with flat 176 x 32 m dorsal flight deck,
## twin armored-silk catamaran gasbags, starboard brass bridge island, 4 arrestor cables,
## 4 spinning turbo-propulsors, armored gun sponsons, glowing saloon portholes, and 2 slung escort skiffs.

const Leviathan = preload("res://game/leviathan_carrier.gd")
const LivingWorld = preload("res://game/living_world.gd")
const Palette = preload("res://game/palette.gd")
const BayFleet = preload("res://game/bay/bay_fleet.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const STEAM_PUFF_SHADER := preload("res://game/shaders/steam_puff.gdshader")
const VOL_CONE_SHADER := preload("res://game/terrain/volumetric_cone.gdshader")

var _mats: Dictionary = {}
var _propulsors: Array[Node3D] = []
var _radar: Node3D
var _searchlight: Node3D
var _port_searchlight: Node3D
var _pennants: Array[Node3D] = []
var _stern_lamps: Array[StandardMaterial3D] = []
var _gun_turrets: Array[Node3D] = []
var _hangar_crane: Node3D
var _broadside_coils: Node3D
var _deck_workshop: Node3D
var _deck_workshop_light: OmniLight3D
var _deck_workshop_label: Label3D
var funnel_steam: Array[GPUParticles3D] = []
var deck_crew: Array[Dictionary] = []
var searchlight_beam: MeshInstance3D
var _steam_mat: ShaderMaterial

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
	var hull_iron := _mat("lev_iron", Color("#2a323c"), 0.52, 0.58)
	var hull_slate := _mat("lev_slate", Color("#3b4754"), 0.62, 0.38)
	var deck_wood: Material = LivingWorld.make_timber_material(Color("#694a34"), 0.58)
	var brass := _mat("lev_brass", Palette.BRASS, 0.34, 0.72)
	var bag_ivory: Material = LivingWorld.make_silk_material(Color("#f0e4ca"), Color("#a63c2d"), Color("#d99c42"), 0.0, 0.24)
	var bag_crimson: Material = LivingWorld.make_silk_material(Color("#f0e4ca"), Color("#a63c2d"), Color("#d99c42"), 1.0, 0.14)
	var cream := _mat("lev_paint", Palette.PARCHMENT, 0.86)
	var glow_amber := _mat("lev_amber", Palette.AMBER_GLOW, 0.35, 0.0, 1.65)
	var glow_green := _mat("lev_green", Color("#54f0b0"), 0.35, 0.0, 1.55)
	var flag_mat := _mat("lev_flag", Color("#c94332"), 0.82)
	flag_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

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

	# 4) Offset Starboard Brass Bridge Island Tower with Arched Multi-Pane Wheelhouse, Searchlight & Flapping Pennants!
	var island := Node3D.new()
	island.position = Vector3(24.5, dy, -12.0)
	add_child(island)
	_box(island, Vector3(11.0, 16.0, 32.0), Vector3(0, 8.0, 0), hull_slate)
	_box(island, Vector3(12.4, 1.6, 33.6), Vector3(0, 15.6, 0), brass)
	# Riveted iron deck-bridge side pilasters & portholes
	for z_pil in [-12.0, -4.0, 4.0, 12.0]:
		_box(island, Vector3(11.6, 15.6, 1.2), Vector3(0, 7.8, z_pil), brass)
	_box(island, Vector3(13.0, 6.4, 19.0), Vector3(-0.5, 19.2, -4.0), hull_iron)
	_box(island, Vector3(13.8, 1.0, 20.0), Vector3(-0.5, 22.8, -4.0), brass)
	_box(island, Vector3(13.4, 2.8, 15.2), Vector3(-0.5, 19.4, -5.0), glow_amber)  # glowing wheelhouse glass
	for z_mul in [-10.0, -5.0, 0.0]:
		_box(island, Vector3(13.7, 3.0, 0.55), Vector3(-0.5, 19.4, z_mul), hull_iron)
	# Twin steam exhaust funnels aft of bridge island + billowing GPU steam stacks!
	_steam_mat = ShaderMaterial.new()
	_steam_mat.shader = STEAM_PUFF_SHADER
	_steam_mat.render_priority = 1
	funnel_steam.clear()
	var funnel_zs := [5.5, 11.5]
	for fi_idx in funnel_zs.size():
		var z_fun: float = float(funnel_zs[fi_idx])
		_cyl(island, 1.6, 2.1, 11.0, Vector3(0, 21.0, z_fun), hull_iron, 10)
		_cyl(island, 1.9, 1.9, 1.4, Vector3(0, 25.8, z_fun), brass, 10)
		var fsteam := GPUParticles3D.new()
		fsteam.name = "CarrierFunnelSteam_%d" % fi_idx
		fsteam.position = Vector3(0.0, 26.8, z_fun)
		fsteam.amount = 34
		fsteam.lifetime = 4.6
		fsteam.preprocess = 3.2
		fsteam.emitting = true
		fsteam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fsteam.visibility_aabb = AABB(Vector3(-14.0, -4.0, -10.0), Vector3(28.0, 32.0, 48.0))
		var fproc := ParticleProcessMaterial.new()
		fproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		fproc.emission_sphere_radius = 1.25
		fproc.direction = Vector3(0.08, 0.85, 0.52).normalized()
		fproc.spread = 18.0
		fproc.initial_velocity_min = 4.2
		fproc.initial_velocity_max = 6.8
		fproc.gravity = Vector3(0.25, 0.9, 1.8)
		fproc.scale_min = 0.85
		fproc.scale_max = 1.45
		var fsc := Curve.new()
		fsc.add_point(Vector2(0.0, 0.55))
		fsc.add_point(Vector2(0.45, 1.45))
		fsc.add_point(Vector2(1.0, 2.45))
		var fsct := CurveTexture.new()
		fsct.curve = fsc
		fproc.scale_curve = fsct
		var fgrad := Gradient.new()
		fgrad.set_color(0, Color(0.95, 0.94, 0.90, 0.0))
		fgrad.add_point(0.16, Color(0.94, 0.92, 0.88, 0.72))
		fgrad.add_point(0.62, Color(0.76, 0.78, 0.82, 0.45))
		fgrad.set_color(1, Color(0.70, 0.74, 0.80, 0.0))
		var fgt := GradientTexture1D.new()
		fgt.gradient = fgrad
		fproc.color_ramp = fgt
		fsteam.process_material = fproc
		var fq := QuadMesh.new()
		fq.size = Vector2(5.4, 5.4)
		fq.material = _steam_mat
		fsteam.draw_pass_1 = fq
		island.add_child(fsteam)
		funnel_steam.append(fsteam)
	# Rotating brass deck searchlight housing + volumetric sweeping searchlight cone!
	_searchlight = Node3D.new()
	_searchlight.position = Vector3(-5.8, 23.6, -11.0)
	island.add_child(_searchlight)
	_cyl(_searchlight, 1.1, 1.3, 2.2, Vector3.ZERO, brass, 10, Vector3(PI * 0.5, 0, 0))
	_box(_searchlight, Vector3(1.8, 1.8, 0.4), Vector3(0, 0, -1.2), glow_amber)
	var bcone := CylinderMesh.new()
	bcone.top_radius = 0.85
	bcone.bottom_radius = 9.8
	bcone.height = 54.0
	bcone.radial_segments = 16
	bcone.cap_top = false
	bcone.cap_bottom = false
	var bmat := ShaderMaterial.new()
	bmat.shader = VOL_CONE_SHADER
	bmat.set_shader_parameter("beam_color", Color("#ffdf94"))
	bmat.set_shader_parameter("intensity", 0.78)
	searchlight_beam = MeshInstance3D.new()
	searchlight_beam.name = "CarrierSearchlightCone"
	searchlight_beam.mesh = bcone
	searchlight_beam.material_override = bmat
	searchlight_beam.position = Vector3(0.0, -7.2, -26.5)
	searchlight_beam.rotation = Vector3(PI * 0.5 - 0.26, 0.0, 0.0)
	searchlight_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_searchlight.add_child(searchlight_beam)
	# Counter-sweeping Port Bow Searchlight Beam for balanced dusk silhouette
	_port_searchlight = Node3D.new()
	_port_searchlight.name = "CarrierPortSearchlight"
	_port_searchlight.position = Vector3(-19.0, dy + 2.2, -74.0)
	add_child(_port_searchlight)
	_cyl(_port_searchlight, 0.9, 1.1, 1.8, Vector3.ZERO, brass, 10, Vector3(PI * 0.5, 0, 0))
	_box(_port_searchlight, Vector3(1.4, 1.4, 0.35), Vector3(0, 0, -1.0), glow_amber)
	var pbeam := MeshInstance3D.new()
	pbeam.name = "CarrierPortSearchlightCone"
	pbeam.mesh = bcone
	pbeam.material_override = bmat
	pbeam.position = Vector3(0.0, -7.2, -26.5)
	pbeam.rotation = Vector3(PI * 0.5 - 0.24, 0.0, 0.0)
	pbeam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_port_searchlight.add_child(pbeam)
	_cyl(island, 0.8, 1.8, 18.0, Vector3(0, 31.0, 2.0), brass, 8)
	# Flapping crimson flagship battle pennant streaming off the masthead!
	var pen := Node3D.new()
	pen.position = Vector3(0, 36.5, 2.5)
	island.add_child(pen)
	_box(pen, Vector3(0.25, 2.8, 16.0), Vector3(0, 0, 8.0), flag_mat)
	_pennants.append(pen)
	_radar = Node3D.new()
	_radar.position = Vector3(0, 40.5, 2.0)
	island.add_child(_radar)
	_box(_radar, Vector3(12.0, 1.6, 0.6), Vector3.ZERO, brass)
	_box(_radar, Vector3(1.2, 1.4, 1.2), Vector3(0, 1.6, 0), glow_amber)
	# Deck Hangar Elevator Outline + Toggleable Brass Gantry Crane Upgrade (Milestone R6!)
	_box(self, Vector3(16.0, 0.16, 22.0), Vector3(-6.0, dy + 0.08, -22.0), hull_iron)
	_box(self, Vector3(14.6, 0.18, 20.6), Vector3(-6.0, dy + 0.09, -22.0), brass)
	_hangar_crane = Node3D.new()
	_hangar_crane.position = Vector3(-14.5, dy, -22.0)
	_hangar_crane.visible = false
	add_child(_hangar_crane)
	_box(_hangar_crane, Vector3(1.6, 14.0, 1.6), Vector3(0.0, 7.0, -9.0), brass)
	_box(_hangar_crane, Vector3(1.6, 14.0, 1.6), Vector3(0.0, 7.0, 9.0), brass)
	_box(_hangar_crane, Vector3(12.0, 1.8, 19.6), Vector3(5.0, 14.2, 0.0), hull_iron)
	_box(_hangar_crane, Vector3(11.6, 1.0, 19.0), Vector3(5.0, 15.2, 0.0), brass)
	_box(_hangar_crane, Vector3(2.2, 1.6, 2.2), Vector3(7.5, 13.0, 0.0), glow_amber)

	# Toggleable Broadside Brass Capacitor Coils flanking all 4 deck gun sponsons (Milestone R6!)
	_broadside_coils = Node3D.new()
	_broadside_coils.visible = false
	add_child(_broadside_coils)
	for side_c in [-1.0, 1.0]:
		for z_c in [-68.0, 66.0]:
			_cyl(_broadside_coils, 1.4, 1.6, 4.6, Vector3(side_c * 24.5, dy + 2.8, z_c), glow_amber, 10)
			_cyl(_broadside_coils, 1.8, 1.8, 0.7, Vector3(side_c * 24.5, dy + 5.2, z_c), brass, 10)

	# Sprint 08 · Onboard Sky-Workshop cabin mounted on starboard flight deck edge (runway x in [-16, +8.3] 100% unobstructed!)
	_deck_workshop = KitVisuals.build_hero_prop("airship_deck_workshop")
	if _deck_workshop == null:
		_deck_workshop = Node3D.new()
		_box(_deck_workshop, Vector3(5.6, 3.4, 8.8), Vector3(0.0, 1.7, 0.0), hull_slate)
	_deck_workshop.name = "AirshipDeckWorkshopGLB"
	_deck_workshop.position = Leviathan.WORKSHOP_LOCAL
	add_child(_deck_workshop)
	_deck_workshop_light = OmniLight3D.new()
	_deck_workshop_light.light_color = Palette.AMBER_GLOW
	_deck_workshop_light.light_energy = 2.4
	_deck_workshop_light.omni_range = 16.0
	_deck_workshop_light.position = Leviathan.WORKSHOP_LOCAL + Vector3(-2.6, 2.4, 0.0)
	add_child(_deck_workshop_light)
	_deck_workshop_label = Label3D.new()
	_deck_workshop_label.name = "DeckWorkshopSign"
	_deck_workshop_label.text = "ONBOARD SKY-WORKSHOP [F / K]\nLOAD & REFIT FINITE STORES"
	_deck_workshop_label.font_size = 24
	_deck_workshop_label.pixel_size = 0.011
	_deck_workshop_label.outline_size = 8
	_deck_workshop_label.outline_modulate = Color("#12191c")
	_deck_workshop_label.modulate = Color("#ffe394")
	_deck_workshop_label.position = Leviathan.WORKSHOP_LOCAL + Vector3(-3.0, 4.75, 0.0)
	_deck_workshop_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(_deck_workshop_label)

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

	# 6) Two Sculpted Docked Escort Seaplanes slung visibly under the carrier's starboard & port booms!
	for side in [-1.0, 1.0]:
		var skiff := Node3D.new()
		skiff.name = "CarrierEscortCraft_%s" % ("R" if side > 0.0 else "L")
		skiff.position = Vector3(side * 28.0, -14.0, 12.0)
		add_child(skiff)
		var dummy_props: Array[Node3D] = []
		var escort_glb := BayFleet.load_craft_model("moth", dummy_props)
		if escort_glb != null and escort_glb.get_child_count() > 0:
			escort_glb.name = "CarrierEscortMothGLB"
			escort_glb.scale = Vector3.ONE * 1.45
			skiff.add_child(escort_glb)
		else:
			_box(skiff, Vector3(3.2, 1.8, 12.0), Vector3.ZERO, bag_crimson)
			_box(skiff, Vector3(15.0, 0.32, 2.4), Vector3(0, 0.9, -0.5), cream)
			_box(skiff, Vector3(4.8, 0.26, 1.2), Vector3(0, 0.8, 5.2), bag_crimson)

	# 7) Rigged Animated Charter Flight-Deck Crew on the starboard bridge apron (100% clear of central runway!)
	deck_crew.clear()
	var av_tmpl := BayVisitors._get_aviator_template()
	if av_tmpl != null:
		var crew_specs := [
			[Vector3(14.8, dy, -22.0), -1.35, "Idle_Torch_Loop", Color("#2a4462"), Color("#e8b64a")],
			[Vector3(14.8, dy, 4.0), -1.65, "Idle_Loop", Color("#3b546c"), Color("#c84632")],
		]
		for ci in crew_specs.size():
			var cs: Array = crew_specs[ci]
			var holder := Node3D.new()
			holder.name = "CarrierDeckCrew_%d" % ci
			holder.position = cs[0] as Vector3
			holder.rotation.y = float(cs[1])
			add_child(holder)
			var inst := av_tmpl.instantiate() as Node3D
			if inst != null:
				inst.name = "CarrierCrewAviatorGLB"
				holder.add_child(inst)
				_tint_deck_crew(inst, _mat("crew_coat_%d" % ci, cs[3] as Color, 0.65, 0.05), _mat("crew_scarf_%d" % ci, cs[4] as Color, 0.78))
				var ap := BayVisitors._find_anim_player(inst)
				if ap != null:
					ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
					var clip := str(cs[2]) if ap.has_animation(str(cs[2])) else "Idle_Loop"
					if ap.has_animation(clip):
						var a := ap.get_animation(clip)
						if a != null:
							a.loop_mode = Animation.LOOP_LINEAR
						ap.play(clip)
						ap.advance(float(ci) * 0.7)
				deck_crew.append({"node": holder, "anim": ap})

func _tint_deck_crew(node: Node, coat_mat: Material, scarf_mat: Material) -> void:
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
		_tint_deck_crew(c, coat_mat, scarf_mat)

func has_visible_refits() -> Dictionary:
	return {
		"crane": _hangar_crane != null and _hangar_crane.visible,
		"broadsides": _broadside_coils != null and _broadside_coils.visible,
	}

func sync_atmosphere(day: float, gold: float, twi: float) -> void:
	if _steam_mat != null:
		_steam_mat.set_shader_parameter("daylight", day)
		_steam_mat.set_shader_parameter("golden", gold)
		_steam_mat.set_shader_parameter("twilight", twi)

func sync_workshop_visual(job_active: bool, status_text: String, clock: float) -> void:
	if _deck_workshop_light != null:
		_deck_workshop_light.light_energy = (3.8 + 1.1 * sin(clock * 11.0)) if job_active else 2.0
	if _deck_workshop_label != null:
		_deck_workshop_label.text = status_text if not status_text.is_empty() else "ONBOARD SKY-WORKSHOP [F / K]\nLOAD & REFIT FINITE STORES"

func sync(carrier: Leviathan, clock: float, dt: float, fortress = null) -> void:
	position = carrier.pos
	rotation = Vector3(0.0, -carrier.yaw, 0.0)
	if fortress != null:
		if _hangar_crane != null:
			_hangar_crane.visible = bool(fortress.upgrade_hangar_crane)
		if _broadside_coils != null:
			_broadside_coils.visible = bool(fortress.upgrade_broadsides)
	var spin := dt * (4.5 + absf(carrier.speed) * 0.65)
	for p in _propulsors:
		p.rotation.z += spin
	if _radar != null:
		_radar.rotation.y += dt * 1.6
	if _searchlight != null:
		_searchlight.rotation.y = sin(clock * 0.75) * 0.65
	if _port_searchlight != null:
		_port_searchlight.rotation.y = -sin(clock * 0.62 + 1.1) * 0.58
	for pen in _pennants:
		pen.rotation.y = sin(clock * 4.8) * 0.18
	for idx in _stern_lamps.size():
		var pulse := 0.85 + 0.75 * sin(clock * 4.2 - float(idx) * 0.7)
		_stern_lamps[idx].emission_energy_multiplier = pulse
	for idx in _gun_turrets.size():
		_gun_turrets[idx].rotation.y = sin(clock * 0.5 + float(idx) * 1.4) * 0.45
	for dc in deck_crew:
		var ap: AnimationPlayer = dc.get("anim", null) as AnimationPlayer
		if ap != null and is_instance_valid(ap):
			ap.advance(dt * 0.95)
