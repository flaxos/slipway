extends RefCounted
## Builds stylized Studio Ghibli KitPiece 3D geometry + build-mode ghosts & socket rings.
## Reuses hand-painted kit_atlas_painted.png when present, paired with weathered timber & metal shaders.

const WorldSign = preload("res://game/rendering/world_sign.gd")
const Palette = preload("res://game/palette.gd")
const LivingWorld = preload("res://game/living_world.gd")
const Archipelago = preload("res://game/terrain/archipelago.gd")

const ATLAS_PATH := "res://game/assets/textures/kit_atlas_painted.png"
const METAL_NOR_PATH := "res://game/assets/textures/polyhaven/rusty_metal_sheet_nor_gl_1k.jpg"
const METAL_ROUGH_PATH := "res://game/assets/textures/polyhaven/rusty_metal_sheet_rough_1k.jpg"
const ROCK_NOR_PATH := "res://game/assets/textures/polyhaven/seaside_rock_nor_gl_1k.jpg"
const ROCK_ROUGH_PATH := "res://game/assets/textures/polyhaven/seaside_rock_rough_1k.jpg"
const KIT_GLB_DIR := "res://game/assets/kit/"
const HERO_GLB_IDS := [
	"tavern_hall", "hangar_slip", "warehouse_depot", "flak_turret_dock", "airship_mast",
	"crane_davit", "fuel_pump_dock", "workbench_shed", "market_hall", "watch_lantern_shack",
	"brass_slip_winch",
	"piling_post", "wharf_deck", "walkway_ramp", "rope_bridge", "stairs_flight",
	"pylon_post", "covered_pier", "cliff_cargo_lift", "crew_bunkhouse", "outpost_beacon",
	"stone_foundation", "truss_beam", "cliff_bracket", "cable_anchor_block",
	"steel_truss_pylon", "drive_axle", "pillow_bearing", "brass_gear_wheel",
	"overhead_pulley", "rope_drum_winch", "drive_belt_span", "stone_counterweight",
	"modular_transfer_station",
	"hand_crank_stand", "waterwheel_mill", "sail_windmill", "steam_boiler_engine",
	"diesel_generator_engine", "flywheel_governor",
	"sawmill_station", "foundry_furnace", "ropeworks_loft", "machine_workshop",
	"biofuel_still",
	"rail_track_segment", "funicular_station", "funicular_ore_cart", "heavy_gantry_crane",
	"skycar_anchor_tower", "skycar_drive_station", "skycar_boarding_platform", "skycar_passenger_cabin",
]

static var _atlas_tex: Texture2D
static var _atlas_checked := false
static var _tex_cache: Dictionary = {}
static var _hero_templates: Dictionary = {}
static var _mats: Dictionary = {}

static func _get_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	var t: Texture2D = Archipelago._load_shared_tex(path)
	_tex_cache[path] = t
	return t

static func _get_atlas() -> Texture2D:
	if _atlas_checked:
		return _atlas_tex
	_atlas_checked = true
	_atlas_tex = _get_tex(ATLAS_PATH)
	return _atlas_tex

static func _mat(key: String, col: Color, rough := 0.80, metal := 0.0, glow := 0.0, use_atlas_quad := -1, world_tile := 0.36) -> Material:
	if _mats.has(key):
		return _mats[key] as Material
	var tex := _get_atlas() if use_atlas_quad >= 0 else null
	if use_atlas_quad == 0 and tex == null:
		var tm: Material = LivingWorld.make_timber_material(col, 0.72)
		_mats[key] = tm
		return tm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	if tex != null:
		m.albedo_texture = tex
		# Scale & offset UV smoothly into the painted quadrant (0=plank, 1=rope, 2=brass/iron, 3=terracotta roof)
		var qx := float(use_atlas_quad % 2) * 0.5
		var qy := float(use_atlas_quad / 2) * 0.5
		m.uv1_scale = Vector3(0.46, 0.46, 0.46)
		m.uv1_offset = Vector3(qx + 0.02, qy + 0.02, 0.0)
		m.set_meta("_npr_world_tile", world_tile)
	# Pair painted Ghibli swatches with tactile CC0 Poly Haven normal & roughness maps in Forward+!
	if glow <= 0.0:
		if metal >= 0.28 or use_atlas_quad in [2, 3]:
			var mnor := _get_tex(METAL_NOR_PATH)
			var mrgh := _get_tex(METAL_ROUGH_PATH)
			if mnor != null:
				m.normal_enabled = true
				m.normal_texture = mnor
				m.normal_scale = 0.68
			if mrgh != null:
				m.roughness_texture = mrgh
		elif use_atlas_quad in [0, 1] or key.find("stone") >= 0:
			var rnor := _get_tex(ROCK_NOR_PATH)
			var rrgh := _get_tex(ROCK_ROUGH_PATH)
			if rnor != null:
				m.normal_enabled = true
				m.normal_texture = rnor
				m.normal_scale = 0.42
			if rrgh != null:
				m.roughness_texture = rrgh
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	_mats[key] = m
	return m

static func _glass_mat(key: String, col: Color) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.14
	m.metallic = 0.08
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m

static func ghost_material(valid: bool) -> StandardMaterial3D:
	var key := "ghost_ok" if valid else "ghost_bad"
	if _mats.has(key):
		return _mats[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#3ef2b6", 0.50) if valid else Color("#ff4b3a", 0.56)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color("#2ce8aa") if valid else Color("#ff3d2e")
	m.emission_energy_multiplier = 1.05 if valid else 1.15
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m

static func build_orientation_chevron(valid: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "GhostOrientationChevron"
	var m := ghost_material(valid)
	# Crisp forward-pointing chevron arrow along -Z so piece facing is unmistakable before click
	_box(root, Vector3(0.22, 0.08, 1.05), Vector3(0.0, 0.0, -0.55), m)
	_box(root, Vector3(0.22, 0.08, 0.68), Vector3(-0.24, 0.0, -0.92), m, Vector3(0.0, -0.68, 0.0))
	_box(root, Vector3(0.22, 0.08, 0.68), Vector3(0.24, 0.0, -0.92), m, Vector3(0.0, 0.68, 0.0))
	return root

static func build_snap_highlight() -> Node3D:
	var root := Node3D.new()
	root.name = "ActiveSnapHighlight"
	var gold := StandardMaterial3D.new()
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.albedo_color = Color("#ffbf24", 0.94)
	gold.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gold.emission_enabled = true
	gold.emission = Color("#ffa814")
	gold.emission_energy_multiplier = 1.15
	var outer := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.62
	tm.rings = 18
	tm.ring_segments = 8
	outer.mesh = tm
	outer.material_override = gold
	outer.position = Vector3(0.0, 0.14, 0.0)
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(outer)
	var pin := _cyl(root, 0.08, 0.16, 1.05, Vector3(0.0, 0.62, 0.0), gold, 10)
	pin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

static func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func _cyl(parent: Node3D, rt: float, rb: float, h: float, pos: Vector3, mat: Material, sides := 8, rot := Vector3.ZERO) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = sides
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func build_piece_node(kit_id: String, as_ghost := false, ghost_valid := true) -> Node3D:
	var root := Node3D.new()
	root.name = "Kit_" + kit_id
	if (kit_id in HERO_GLB_IDS) and _hero_templates.has(kit_id):
		var cached_tmpl: PackedScene = _hero_templates.get(kit_id, null) as PackedScene
		if cached_tmpl != null:
			var dup_fast := cached_tmpl.instantiate() as Node3D
			if dup_fast != null:
				dup_fast.name = "HeroGLB_" + kit_id
				root.add_child(dup_fast)
				if as_ghost:
					_apply_ghost_recursive(root, ghost_material(ghost_valid))
				return root

	var timber := _mat("k_timber", Color("#f2dcb8") if _get_atlas() != null else Color("#7d5b3e"), 0.78, 0.0, 0.0, 0)
	var timber_dark := _mat("k_timber_dk", Color("#bca07a") if _get_atlas() != null else Color("#4b3829"), 0.86, 0.0, 0.0, 0)
	var rope := _mat("k_rope", Color("#e6d1a4") if _get_atlas() != null else Color("#9a7e53"), 0.90, 0.0, 0.0, 1)
	var iron := _mat("k_iron", Color("#a2acb6") if _get_atlas() != null else Color("#46505a"), 0.56, 0.14, 0.0, 2)
	var brass := _mat("k_brass", Color("#ffd070"), 0.36, 0.18, 0.0, 2)
	var roof := _mat("k_roof", Color("#e09878") if _get_atlas() != null else Color("#b6543d"), 0.84, 0.0, 0.0, 3, 0.42)
	var copper := _mat("k_copper", Color("#e28252"), 0.45, 0.16, 0.0, 2, 0.40)
	var glow := _mat("k_glow", Palette.AMBER_GLOW, 0.3, 0.0, 1.9)
	var warn := _mat("k_warn", Color("#ff5238"), 0.5, 0.0, 1.4, -1)
	var float_drum := _mat("k_float", Color("#3b647d"), 0.54, 0.24, 0.0, 2, 0.42)
	var coral_glow := _mat("k_coral", Color("#56f2d8"), 0.26, 0.0, 1.85)
	var coral_crust := _mat("k_coral_crust", Color("#46b09c"), 0.82, 0.04, 0.0, 1, 0.44)
	var stone := _mat("k_basalt_stone", Color("#585d63"), 0.88, 0.04, 0.0, -1, 0.32)
	var stone_lt := _mat("k_mortar_stone", Color("#858276"), 0.86, 0.02, 0.0, -1, 0.34)
	var soot_iron := _mat("k_soot_iron", Color("#32373c"), 0.62, 0.32, 0.0, 2, 0.38)
	var leather_belt := _mat("k_leather_belt", Color("#6c3e24"), 0.78, 0.0, 0.0, 1, 0.40)
	var mint_trim := _mat("k_mint_trim", Color("#46a894"), 0.68, 0.04, 0.0, -1)
	var peach_canvas := _mat("k_peach_canvas", Color("#e8be90"), 0.82, 0.0, 0.0, -1)
	var cabin_glass := _glass_mat("k_cabin_glass", Color("#7fd2e0", 0.28))

	if kit_id in HERO_GLB_IDS:
		var hero_slots := {
			"Timber": timber,
			"TimberDark": timber_dark,
			"Rope": rope,
			"RopeHemp": rope,
			"Iron": iron,
			"SootIron": soot_iron,
			"Brass": brass,
			"Copper": copper,
			"Roof": roof,
			"Glow": glow,
			"Warn": warn,
			"Float": float_drum,
			"Coral": coral_glow,
			"CoralCrust": coral_crust,
			"BasaltStone": stone,
			"MortarStone": stone_lt,
			"LeatherBelt": leather_belt,
			"MintTrim": mint_trim,
			"PeachCanvas": peach_canvas,
			"CabinGlass": cabin_glass,
		}
		var hero := _build_hero_glb(kit_id, hero_slots)
		if hero != null:
			root.add_child(hero)
			if as_ghost:
				_apply_ghost_recursive(root, ghost_material(ghost_valid))
			return root

	match kit_id:
		"piling_post":
			for sx in [-0.75, 0.75]:
				for sz in [-0.75, 0.75]:
					_cyl(root, 0.16, 0.21, 3.8, Vector3(sx, -1.7, sz), timber_dark, 8)
					_cyl(root, 0.20, 0.20, 0.22, Vector3(sx, -0.02, sz), rope, 8)
			_box(root, Vector3(2.2, 0.16, 2.2), Vector3(0, -0.08, 0), timber)
			_box(root, Vector3(1.9, 0.14, 0.14), Vector3(0, -1.0, 0.75), timber_dark, Vector3(0, 0, 0.65))
			_box(root, Vector3(1.9, 0.14, 0.14), Vector3(0, -1.0, -0.75), timber_dark, Vector3(0, 0, -0.65))

		"wharf_deck":
			for cx in [-1.75, 1.75]:
				for cz in [-1.75, 1.75]:
					_cyl(root, 0.15, 0.19, 3.6, Vector3(cx, -1.8, cz), timber_dark, 7)
			for sx in [-1.5, 0.0, 1.5]:
				_box(root, Vector3(0.20, 0.24, 3.96), Vector3(sx, -0.22, 0), timber_dark)
			for pi in 5:
				var pz := -1.6 + float(pi) * 0.8
				_box(root, Vector3(3.96, 0.14, 0.72), Vector3(0, -0.07, pz), timber if pi % 2 == 0 else timber_dark)
			# Corner mooring bollards, coiled deck rope & blue oil-drum pontoon floats
			_cyl(root, 0.14, 0.16, 0.62, Vector3(1.72, 0.30, -1.72), iron, 8)
			_cyl(root, 0.17, 0.17, 0.16, Vector3(1.72, 0.24, -1.72), rope, 8)
			_cyl(root, 0.30, 0.30, 0.12, Vector3(-1.3, 0.06, 1.3), rope, 10)
			for fx in [-1.4, 1.4]:
				_cyl(root, 0.28, 0.28, 1.15, Vector3(fx, -0.45, 0.0), _mat("k_float", Color("#3b647d"), 0.55, 0.35), 10, Vector3(PI * 0.5, 0, 0))

		"walkway_ramp":
			for cz in [-1.7, 1.7]:
				for sx in [-1.25, 1.25]:
					_cyl(root, 0.13, 0.16, 3.4, Vector3(sx, -1.7, cz), timber_dark, 7)
					_cyl(root, 0.08, 0.09, 1.1, Vector3(sx, 0.55, cz), timber, 6)
			for sx in [-1.0, 1.0]:
				_box(root, Vector3(0.18, 0.20, 3.96), Vector3(sx, -0.20, 0), timber_dark)
			for pi in 6:
				_box(root, Vector3(2.96, 0.12, 0.58), Vector3(0, -0.06, -1.65 + float(pi) * 0.66), timber if pi % 2 == 0 else timber_dark)
			# Rope handrails
			for sx in [-1.25, 1.25]:
				_cyl(root, 0.032, 0.032, 3.6, Vector3(sx, 0.98, 0), rope, 6, Vector3(PI * 0.5, 0, 0))

		"rope_bridge":
			for cz in [-2.8, 2.8]:
				for sx in [-1.05, 1.05]:
					_cyl(root, 0.12, 0.15, 3.8, Vector3(sx, -1.4, cz), timber_dark, 7)
					_cyl(root, 0.10, 0.12, 1.45, Vector3(sx, 0.72, cz), timber, 6)
			for pi in 9:
				var t := (float(pi) / 8.0) - 0.5
				var sag := -0.18 * (1.0 - 4.0 * t * t)
				_box(root, Vector3(2.2, 0.11, 0.54), Vector3(0, sag - 0.05, t * 5.3), timber if pi % 2 == 0 else timber_dark)
			for sx in [-1.05, 1.05]:
				_cyl(root, 0.038, 0.038, 5.8, Vector3(sx, 1.05, 0), rope, 6, Vector3(PI * 0.5, 0, 0))
				_cyl(root, 0.034, 0.034, 5.8, Vector3(sx, 0.05, 0), rope, 6, Vector3(PI * 0.5, 0, 0))

		"stairs_flight":
			for sx in [-1.15, 1.15]:
				_box(root, Vector3(0.18, 0.28, 4.65), Vector3(sx, 1.15, 0), timber_dark, Vector3(0.54, 0, 0))
				_cyl(root, 0.08, 0.08, 1.1, Vector3(sx, 0.55, 1.85), timber, 6)
				_cyl(root, 0.08, 0.08, 1.1, Vector3(sx, 2.95, -1.85), timber, 6)
				_box(root, Vector3(0.06, 0.06, 4.65), Vector3(sx, 2.25, 0), rope, Vector3(0.54, 0, 0))
			for si in 8:
				var frac := (float(si) + 0.5) / 8.0
				_box(root, Vector3(2.3, 0.14, 0.52), Vector3(0, frac * 2.4 - 0.06, 2.0 - frac * 4.0), timber)

		"pylon_post":
			for sx in [-0.62, 0.62]:
				_cyl(root, 0.10, 0.15, 4.2, Vector3(sx, 2.1, 0), timber_dark, 7, Vector3(0, 0, -sx * 0.18))
			_box(root, Vector3(1.6, 0.16, 1.6), Vector3(0, 0.08, 0), timber)
			_box(root, Vector3(1.4, 0.18, 0.22), Vector3(0, 3.6, 0), iron)
			_cyl(root, 0.34, 0.34, 0.14, Vector3(0, 3.85, 0.18), brass, 12, Vector3(PI * 0.5, 0, 0))
			_box(root, Vector3(0.24, 0.30, 0.24), Vector3(0, 4.25, 0), glow)

		"crane_davit":
			_box(root, Vector3(2.6, 0.22, 2.6), Vector3(0, -0.11, 0), timber_dark)
			for c in [Vector3(-0.6, 0, -0.6), Vector3(0.6, 0, -0.6), Vector3(-0.6, 0, 0.6), Vector3(0.6, 0, 0.6)]:
				_box(root, Vector3(0.14, 4.8, 0.14), c + Vector3(0, 2.4, 0), iron)
			_box(root, Vector3(1.5, 0.16, 1.5), Vector3(0, 4.75, 0), timber)
			_box(root, Vector3(0.26, 0.26, 5.2), Vector3(0, 5.1, -1.8), iron, Vector3(0.28, 0, 0))
			_cyl(root, 0.03, 0.03, 2.4, Vector3(0, 4.4, -4.1), rope, 6)
			_box(root, Vector3(0.45, 0.36, 0.45), Vector3(0, 3.1, -4.1), brass)

		"workbench_shed":
			_box(root, Vector3(3.96, 0.18, 3.96), Vector3(0, -0.09, 0), timber)
			for c in [Vector3(-1.7, 0, -1.7), Vector3(1.7, 0, -1.7), Vector3(-1.7, 0, 1.7), Vector3(1.7, 0, 1.7)]:
				_cyl(root, 0.11, 0.13, 2.8, c + Vector3(0, 1.4, 0), timber_dark, 7)
			# Corrugated/shingled roof tilted cleanly
			_box(root, Vector3(4.3, 0.16, 4.3), Vector3(0, 2.85, 0), roof, Vector3(0.14, 0, 0))
			# Heavy oak carpenter bench, anvil block & brass lantern
			_box(root, Vector3(2.4, 0.95, 1.05), Vector3(0, 0.48, -0.9), timber_dark)
			_box(root, Vector3(2.55, 0.12, 1.18), Vector3(0, 0.98, -0.9), timber)
			_box(root, Vector3(0.45, 0.32, 0.26), Vector3(-0.65, 1.16, -0.9), iron)
			# Copper boiler drum + steam chimney on starboard corner (vents live steam plume + weld sparks in G3!)
			_cyl(root, 0.42, 0.46, 1.25, Vector3(1.25, 0.65, -0.9), copper, 10)
			_cyl(root, 0.12, 0.14, 1.6, Vector3(1.25, 2.05, -0.9), iron, 8)
			_box(root, Vector3(0.28, 0.34, 0.28), Vector3(1.5, 2.45, 1.5), glow)

		"fuel_pump_dock":
			_box(root, Vector3(3.96, 0.18, 3.96), Vector3(0, -0.09, 0), timber)
			# Copper cylindrical fuel tank on timber cradle + sight-glass brass dispenser + coiled hose
			_cyl(root, 0.72, 0.72, 2.3, Vector3(-0.7, 1.12, -0.7), copper, 12, Vector3(0, 0, PI * 0.5))
			for cx in [-1.4, 0.0]:
				_box(root, Vector3(0.22, 0.55, 1.35), Vector3(cx, 0.28, -0.7), timber_dark)
			_box(root, Vector3(0.55, 1.55, 0.55), Vector3(1.15, 0.78, -0.6), iron)
			_box(root, Vector3(0.36, 0.36, 0.36), Vector3(1.15, 1.72, -0.6), brass)
			# Rolling ribbed fuel drums & copper boiler chimney
			_cyl(root, 0.32, 0.32, 0.85, Vector3(-1.1, 0.34, 1.15), roof, 10, Vector3(PI * 0.5, 0.35, 0))
			_cyl(root, 0.32, 0.32, 0.85, Vector3(-0.1, 0.34, 1.35), copper, 10, Vector3(0, 0, PI * 0.5))
			if not as_ghost:
				var fuel_lbl := WorldSign.new()
				fuel_lbl.text = "STARTER FUEL RESERVE"
				fuel_lbl.font_size = 24
				fuel_lbl.pixel_size = 0.0065
				fuel_lbl.modulate = Palette.BRASS_BRIGHT
				fuel_lbl.position = Vector3(-0.6, 1.98, -0.7)
				fuel_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				root.add_child(fuel_lbl)
			_cyl(root, 0.09, 0.10, 2.8, Vector3(1.65, 1.4, 1.55), iron, 8)
			_box(root, Vector3(0.34, 0.42, 0.34), Vector3(1.65, 2.88, 1.55), glow)

		"watch_lantern_shack":
			_box(root, Vector3(3.96, 0.18, 3.96), Vector3(0, -0.09, 0), timber_dark)
			_box(root, Vector3(3.2, 2.4, 3.0), Vector3(0, 1.2, 0.2), timber)
			for side in [-1.0, 1.0]:
				_box(root, Vector3(2.2, 0.18, 3.7), Vector3(side * 0.92, 2.82, 0.15), roof, Vector3(0, 0, -side * 0.46))
			_box(root, Vector3(0.9, 1.75, 0.14), Vector3(0, 0.88, -1.32), timber_dark)
			_box(root, Vector3(0.95, 0.85, 0.12), Vector3(-0.95, 1.35, -1.32), glow)
			_box(root, Vector3(0.95, 0.85, 0.12), Vector3(0.95, 1.35, -1.32), glow)
			_box(root, Vector3(0.32, 0.38, 0.32), Vector3(1.3, 2.15, -1.55), glow)

		"brass_slip_winch":
			_box(root, Vector3(3.96, 0.18, 3.96), Vector3(0, -0.09, 0), timber_dark)
			for rz in [-0.7, 0.7]:
				_box(root, Vector3(3.4, 0.22, 0.28), Vector3(0, 0.11, rz), iron)
			_cyl(root, 0.62, 0.62, 1.5, Vector3(-0.75, 0.95, 0), copper, 12)
			_cyl(root, 0.55, 0.55, 1.2, Vector3(0.55, 0.75, 0), brass, 12, Vector3(0, 0, PI * 0.5))
			_cyl(root, 0.45, 0.45, 1.0, Vector3(0.55, 0.75, 0), rope, 10, Vector3(0, 0, PI * 0.5))
			_box(root, Vector3(0.32, 0.36, 0.32), Vector3(-1.55, 1.75, -1.55), glow)

		"covered_pier":
			for cx in [-1.75, 1.75]:
				for cz in [-1.75, 1.75]:
					_cyl(root, 0.14, 0.18, 3.6, Vector3(cx, -1.8, cz), timber_dark, 7)
					_cyl(root, 0.10, 0.11, 2.8, Vector3(cx, 1.4, cz), timber, 7)
			_box(root, Vector3(3.96, 0.16, 3.96), Vector3(0, -0.08, 0), timber)
			for side in [-1.0, 1.0]:
				_box(root, Vector3(2.35, 0.16, 4.15), Vector3(side * 1.0, 3.05, 0), roof, Vector3(0, 0, -side * 0.36))
			_box(root, Vector3(0.34, 0.42, 0.34), Vector3(0, 2.6, -1.65), glow)

		"cliff_cargo_lift":
			for cx in [-1.55, 1.55]:
				for cz in [-1.55, 1.55]:
					_cyl(root, 0.15, 0.18, 3.6, Vector3(cx, -1.8, cz), timber_dark, 7)
					_box(root, Vector3(0.24, 5.1, 0.24), Vector3(cx, 2.55, cz), timber)
			_box(root, Vector3(3.56, 0.18, 3.56), Vector3(0, -0.09, 0), timber_dark)
			_box(root, Vector3(3.5, 0.26, 0.38), Vector3(0, 4.85, 0), brass)
			_box(root, Vector3(0.38, 0.26, 3.5), Vector3(0, 4.85, 0), iron)
			_cyl(root, 0.52, 0.52, 0.32, Vector3(0, 4.92, 0), brass, 12, Vector3(PI * 0.5, 0, 0))
			_box(root, Vector3(1.85, 0.14, 1.85), Vector3(0, 1.35, 0), timber)
			for rz in [-0.88, 0.88]:
				_box(root, Vector3(1.85, 0.72, 0.08), Vector3(0, 1.72, rz), timber_dark)
			for sx in [-0.72, 0.72]:
				_cyl(root, 0.05, 0.05, 3.4, Vector3(sx, 3.1, 0), rope, 6)
			_cyl(root, 0.35, 0.35, 0.8, Vector3(-1.35, 2.2, 1.35), copper, 10)
			_box(root, Vector3(0.30, 0.34, 0.30), Vector3(1.42, 4.45, -1.42), glow)

		"tavern_hall":
			for cx in [-2.5, 2.5]:
				for cz in [-2.3, 2.3]:
					_cyl(root, 0.16, 0.20, 3.4, Vector3(cx, -1.7, cz), timber_dark, 7)
					_cyl(root, 0.12, 0.13, 3.2, Vector3(cx, 1.6, cz), timber, 7)
			_box(root, Vector3(5.5, 0.22, 5.1), Vector3(0, -0.11, 0), timber)
			_box(root, Vector3(4.4, 2.6, 3.8), Vector3(0, 1.3, 0.3), timber_dark)
			for gx in [-1.2, 1.2]:
				_box(root, Vector3(0.95, 1.05, 0.10), Vector3(gx, 1.55, -1.62), glow)
			_box(root, Vector3(2.8, 0.9, 0.75), Vector3(0, 0.45, -2.05), timber)
			for tx in [-1.5, 1.5]:
				_cyl(root, 0.38, 0.42, 0.72, Vector3(tx, 0.36, -2.1), copper, 10)
			for side in [-1.0, 1.0]:
				_box(root, Vector3(3.15, 0.18, 5.5), Vector3(side * 1.45, 3.35, 0), roof, Vector3(0, 0, -side * 0.38))
			_cyl(root, 0.18, 0.22, 1.7, Vector3(-1.4, 4.05, 1.2), copper, 8)
			for lx in [-2.0, -0.7, 0.7, 2.0]:
				_box(root, Vector3(0.24, 0.30, 0.24), Vector3(lx, 2.75, -2.35), glow)

		"crew_bunkhouse":
			for cx in [-1.95, 1.95]:
				for cz in [-1.95, 1.95]:
					_cyl(root, 0.14, 0.18, 3.4, Vector3(cx, -1.7, cz), timber_dark, 7)
			_box(root, Vector3(4.36, 0.20, 4.36), Vector3(0, -0.10, 0), timber)
			_box(root, Vector3(3.5, 2.3, 3.4), Vector3(0, 1.15, 0.1), timber)
			for gx in [-0.95, 0.95]:
				_box(root, Vector3(0.75, 0.85, 0.10), Vector3(gx, 1.35, -1.62), glow)
			for side in [-1.0, 1.0]:
				_box(root, Vector3(2.55, 0.16, 4.3), Vector3(side * 1.12, 2.82, 0), roof, Vector3(0, 0, -side * 0.40))
			_box(root, Vector3(0.30, 0.36, 0.30), Vector3(0, 2.15, -1.95), glow)

		"flak_turret_dock":
			for cx in [-1.4, 1.4]:
				for cz in [-1.4, 1.4]:
					_cyl(root, 0.14, 0.18, 3.4, Vector3(cx, -1.7, cz), timber_dark, 7)
			_box(root, Vector3(3.36, 0.22, 3.36), Vector3(0, -0.11, 0), timber_dark)
			_cyl(root, 0.92, 1.08, 1.05, Vector3(0, 0.52, 0), iron, 10)
			_box(root, Vector3(1.55, 1.05, 1.45), Vector3(0, 1.45, 0), brass)
			_box(root, Vector3(1.75, 1.15, 0.16), Vector3(0, 1.55, -0.78), iron, Vector3(-0.22, 0, 0))
			for bx in [-0.28, 0.28]:
				_cyl(root, 0.08, 0.10, 2.55, Vector3(bx, 1.75, -1.55), iron, 8, Vector3(PI * 0.5 + 0.32, 0, 0))
			_box(root, Vector3(0.30, 0.32, 0.30), Vector3(0.72, 2.12, 0.62), _mat("k_warn", Color("#ff5238"), 0.5, 0.0, 1.4, -1))

		"hangar_slip":
			_box(root, Vector3(6.3, 0.22, 6.3), Vector3(0, -0.11, 0), timber_dark)
			for sx in [-2.85, 2.85]:
				_box(root, Vector3(0.42, 4.2, 6.0), Vector3(sx, 2.1, 0), iron)
				_box(root, Vector3(3.6, 0.26, 6.2), Vector3(sx * 0.52, 4.65, 0), iron, Vector3(0, 0, -signf(sx) * 0.34))
			_box(root, Vector3(5.8, 3.8, 0.32), Vector3(0, 1.9, 2.85), timber)
			_box(root, Vector3(5.8, 0.34, 0.38), Vector3(0, 4.05, -2.85), brass)
			_box(root, Vector3(0.42, 0.42, 0.42), Vector3(0, 4.55, -2.95), glow)

		"market_hall":
			_box(root, Vector3(5.7, 0.20, 5.1), Vector3(0, -0.10, 0), timber)
			for cx in [-2.6, 0.0, 2.6]:
				for cz in [-2.2, 2.2]:
					_cyl(root, 0.12, 0.14, 3.2, Vector3(cx, 1.6, cz), timber_dark, 7)
			for si in [-1.5, 1.5]:
				_box(root, Vector3(2.1, 0.95, 1.3), Vector3(si, 0.48, -0.8), timber_dark)
				_box(root, Vector3(0.8, 0.5, 0.8), Vector3(si, 1.2, -0.8), roof)
			_box(root, Vector3(6.1, 0.22, 5.4), Vector3(0, 3.35, 0), roof, Vector3(0.14, 0, 0))
			for lx in [-1.8, 0.0, 1.8]:
				_box(root, Vector3(0.28, 0.32, 0.28), Vector3(lx, 2.85, -2.35), glow)

		"warehouse_depot":
			_box(root, Vector3(5.3, 0.22, 5.1), Vector3(0, -0.11, 0), timber_dark)
			_box(root, Vector3(4.9, 3.4, 4.6), Vector3(0, 1.7, 0.1), timber)
			for side in [-1.0, 1.0]:
				_box(root, Vector3(3.15, 0.20, 5.2), Vector3(side * 1.35, 3.95, 0.1), roof, Vector3(0, 0, -side * 0.35))
			_box(root, Vector3(2.2, 2.4, 0.18), Vector3(0, 1.2, -2.25), brass)
			_box(root, Vector3(0.95, 0.75, 0.95), Vector3(-1.8, 0.38, -2.6), timber_dark)
			_box(root, Vector3(0.32, 0.36, 0.32), Vector3(1.5, 2.9, -2.3), glow)

		"outpost_beacon":
			_box(root, Vector3(2.76, 0.22, 2.76), Vector3(0, -0.11, 0), timber_dark)
			for cx in [-0.85, 0.85]:
				for cz in [-0.85, 0.85]:
					_box(root, Vector3(0.20, 5.2, 0.20), Vector3(cx * 0.82, 2.6, cz * 0.82), iron, Vector3(cz * 0.06, 0, -cx * 0.06))
			_box(root, Vector3(1.6, 0.24, 1.6), Vector3(0, 5.25, 0), brass)
			_cyl(root, 0.42, 0.42, 0.18, Vector3(0, 5.65, 0), copper, 10, Vector3(PI * 0.5, 0, 0))
			_box(root, Vector3(0.38, 0.46, 0.38), Vector3(0, 6.05, 0), glow)

		"airship_mast":
			_box(root, Vector3(5.5, 0.26, 5.5), Vector3(0, -0.13, 0), timber_dark)
			_box(root, Vector3(4.0, 0.42, 4.0), Vector3(0, 0.21, 0), iron)
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					_box(root, Vector3(0.36, 49.0, 0.36), Vector3(sx * 1.45, 24.5, sz * 1.45), iron, Vector3(sz * 0.022, 0, -sx * 0.022))
			for cy in [10.0, 20.0, 30.0, 40.0, 47.2]:
				_box(root, Vector3(3.6 - cy * 0.032, 0.36, 3.6 - cy * 0.032), Vector3(0, cy, 0), iron)
			# Boarding lift cage & vertical elevator guide rail
			_box(root, Vector3(1.5, 2.5, 1.5), Vector3(2.05, 1.35, 0), copper)
			_box(root, Vector3(0.30, 48.0, 0.30), Vector3(2.0, 24.0, 0.8), brass)
			# Monumental 48 m Observation Crow's Nest & Seaward Airship Boarding Boom
			_box(root, Vector3(5.0, 0.36, 5.0), Vector3(0, 48.0, 0), timber)
			_box(root, Vector3(5.2, 0.20, 5.2), Vector3(0, 47.75, 0), brass)
			_box(root, Vector3(1.4, 0.32, 7.2), Vector3(0, 48.2, -5.2), brass)
			_box(root, Vector3(0.75, 1.5, 0.75), Vector3(0, 50.6, 0), brass)
			_box(root, Vector3(0.65, 0.72, 0.65), Vector3(0, 51.7, 0), glow)
			_box(root, Vector3(0.16, 0.85, 2.4), Vector3(0, 50.2, 1.6), roof)

		_:
			_box(root, Vector3(3.0, 1.0, 3.0), Vector3(0, 0.5, 0), timber)

	if as_ghost:
		var gm := ghost_material(ghost_valid)
		_apply_ghost_recursive(root, gm)
	return root

static func _apply_ghost_recursive(node: Node, gm: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = gm
	for c in node.get_children():
		_apply_ghost_recursive(c, gm)

static func build_hero_prop(glb_id: String) -> Node3D:
	if _hero_templates.has(glb_id):
		var cached_prop: PackedScene = _hero_templates.get(glb_id, null) as PackedScene
		if cached_prop == null:
			return null
		var dup_prop := cached_prop.instantiate() as Node3D
		if dup_prop != null:
			dup_prop.name = "HeroGLB_" + glb_id
		return dup_prop
	var timber := _mat("k_timber", Color("#f2dcb8") if _get_atlas() != null else Color("#7d5b3e"), 0.78, 0.0, 0.0, 0)
	var timber_dark := _mat("k_timber_dk", Color("#bca07a") if _get_atlas() != null else Color("#4b3829"), 0.86, 0.0, 0.0, 0)
	var rope := _mat("k_rope", Color("#e6d1a4") if _get_atlas() != null else Color("#9a7e53"), 0.90, 0.0, 0.0, 1)
	var iron := _mat("k_iron", Color("#a2acb6") if _get_atlas() != null else Color("#46505a"), 0.56, 0.14, 0.0, 2)
	var brass := _mat("k_brass", Color("#ffd070"), 0.36, 0.18, 0.0, 2)
	var roof := _mat("k_roof", Color("#e09878") if _get_atlas() != null else Color("#b6543d"), 0.84, 0.0, 0.0, 3, 0.42)
	var copper := _mat("k_copper", Color("#e28252"), 0.45, 0.16, 0.0, 2, 0.40)
	var glow := _mat("k_glow", Palette.AMBER_GLOW, 0.3, 0.0, 1.9)
	var warn := _mat("k_warn", Color("#ff5238"), 0.5, 0.0, 1.4, -1)
	var float_drum := _mat("k_float", Color("#3b647d"), 0.54, 0.24, 0.0, 2, 0.42)
	var coral_glow := _mat("k_coral", Color("#56f2d8"), 0.26, 0.0, 1.85)
	var coral_crust := _mat("k_coral_crust", Color("#46b09c"), 0.82, 0.04, 0.0, 1, 0.44)
	var sail := _mat("k_sail", Color("#b83226"), 0.86, 0.0, 0.0, -1)
	var cream_sail := _mat("k_cream_sail", Color("#f2e5c6"), 0.88, 0.0, 0.0, -1)
	var teal_hull := _mat("k_teal_hull", Color("#2d6964"), 0.72, 0.02, 0.0, -1)
	var silk_gold := _mat("k_silk_gold", Color("#f0b84c"), 0.76, 0.0, 0.0, -1)
	var plaster := _mat("k_plaster", Color("#e8dec8"), 0.86, 0.0, 0.0, -1)
	var glow_red := _mat("k_glow_red", Color("#ff683a"), 0.30, 0.0, 2.0)
	var stone := _mat("k_basalt_stone", Color("#585d63"), 0.88, 0.04, 0.0, -1, 0.32)
	var stone_lt := _mat("k_mortar_stone", Color("#858276"), 0.86, 0.02, 0.0, -1, 0.34)
	var soot_iron := _mat("k_soot_iron", Color("#32373c"), 0.62, 0.32, 0.0, 2, 0.38)
	var leather_belt := _mat("k_leather_belt", Color("#6c3e24"), 0.78, 0.0, 0.0, 1, 0.40)
	var mint_trim := _mat("k_mint_trim", Color("#46a894"), 0.68, 0.04, 0.0, -1)
	var peach_canvas := _mat("k_peach_canvas", Color("#e8be90"), 0.82, 0.0, 0.0, -1)
	var cabin_glass := _glass_mat("k_cabin_glass", Color("#7fd2e0", 0.28))
	var flume_water := _mat("k_flume_water", Color("#3cd6d0"), 0.16, 0.08, 0.42, -1)
	return _build_hero_glb(glb_id, {
		"Timber": timber, "TimberDark": timber_dark, "Rope": rope, "RopeHemp": rope, "Iron": iron,
		"SootIron": soot_iron, "Brass": brass, "Copper": copper, "Roof": roof, "Glow": glow, "Warn": warn,
		"Float": float_drum, "Coral": coral_glow, "CoralCrust": coral_crust,
		"Sail": sail, "CreamSail": cream_sail, "TealHull": teal_hull,
		"SilkGold": silk_gold, "Plaster": plaster,
		"BannerRed": sail, "GlowVermilion": glow_red,
		"BasaltStone": stone, "MortarStone": stone_lt,
		"LeatherBelt": leather_belt, "MintTrim": mint_trim, "PeachCanvas": peach_canvas,
		"CabinGlass": cabin_glass, "FlumeWater": flume_water,
	})

static func _build_hero_glb(kit_id: String, hero_slots: Dictionary) -> Node3D:
	var tmpl: PackedScene = _hero_templates.get(kit_id, null) as PackedScene
	if tmpl == null and not _hero_templates.has(kit_id):
		var path := KIT_GLB_DIR + kit_id + ".glb"
		var abs_p := ProjectSettings.globalize_path(path)
		if not FileAccess.file_exists(abs_p):
			path = "res://game/assets/props/" + kit_id + ".glb"
			abs_p = ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_p):
			var doc := GLTFDocument.new()
			var st := GLTFState.new()
			if doc.append_from_file(path, st) == OK:
				var gen := doc.generate_scene(st)
				if gen is Node3D:
					_hydrate_hero_materials(gen, hero_slots)
					_set_owner_recursive(gen, gen)
					var ps := PackedScene.new()
					if ps.pack(gen) == OK:
						tmpl = ps
					gen.free()
		_hero_templates[kit_id] = tmpl
	if tmpl == null:
		return null
	var dup := tmpl.instantiate() as Node3D
	if dup != null:
		dup.name = "HeroGLB_" + kit_id
	return dup

static func _set_owner_recursive(node: Node, owner: Node) -> void:
	for c in node.get_children():
		c.owner = owner
		_set_owner_recursive(c, owner)

static func _hydrate_hero_materials(node: Node, hero_slots: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(si)
				if sm != null:
					var mname := sm.resource_name
					if hero_slots.has(mname):
						mi.set_surface_override_material(si, hero_slots[mname] as Material)
	for c in node.get_children():
		_hydrate_hero_materials(c, hero_slots)

static func update_ghost_tint(ghost: Node3D, valid: bool) -> void:
	if ghost != null:
		_apply_ghost_recursive(ghost, ghost_material(valid))

static func clear_static_caches() -> void:
	_atlas_tex = null
	_atlas_checked = false
	_tex_cache.clear()
	_hero_templates.clear()
	_mats.clear()
