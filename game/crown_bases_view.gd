extends Node3D
## Phase E7 3D world view:
## 1) Starter-archipelago Crown settlements & airfields (Wren's Crown Village & Airstrip,
##    Lampwick Bluff Market & Lighthouse) + sculpted volcanic sea-cave grottos (Wren's & Bellwater).
## 2) Dynamic modular 3D player-built Mesa Base structures across all 3 claimable plateaus
##    (Grade Airstrip Pad, Cliff-Top Hangar & Workshop, Crown Airship Mooring Mast, Settlement & Windmill).
## 3) Glowing brass Sea-Cave Chart Buoys inside all 3 discoverable grottos.

const Archipelago = preload("res://game/terrain/archipelago.gd")
const Contact = preload("res://game/shore_contact.gd")
const Palette = preload("res://game/palette.gd")
const CrownBases = preload("res://game/crown_bases.gd")

const IRON := Color("#3a4a4b")
const BRICK := Color("#a85d46")
const SLATE := Color("#4f646b")
const LIME := Color("#d8c7a3")
const COPPER := Color("#88a590")
const SOOT := Color("#454c4d")

var world
var _rock_mat: ShaderMaterial
var _masonry_mat: ShaderMaterial
var _crags: Array[ArrayMesh] = []
var rotors: Array[Node3D] = []
var beacons: Array[Node3D] = []
var site_groups: Dictionary = {}   # site_id -> {pad, hangar, mast, town, label}
var cave_buoys: Dictionary = {}    # cave_id -> {root, lantern_mat}

func _ready() -> void:
	world = get_parent()
	_rock_mat = Archipelago.shared_rock_material()
	_masonry_mat = Archipelago.shared_masonry_material()
	_crags = Archipelago.shared_crag_meshes()
	_build_wrens_crown_village_and_strip()
	_build_lampwick_bluff_market()
	_build_archipelago_sea_caves()
	_build_modular_mesa_bases()
	_build_cave_chart_buoys()

func _crag(parent: Node3D, idx: int, pos: Vector3, scale_v: Vector3, rot_v := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _crags[posmod(idx, _crags.size())]
	mi.position = pos
	mi.scale = scale_v
	mi.rotation = rot_v
	mi.material_override = _rock_mat
	parent.add_child(mi)
	return mi

func _cottage(parent: Node3D, at: Vector3, size: Vector3, stucco: Color, roof: Color) -> void:
	world.box(parent, size, at + Vector3(0.0, size.y * 0.5, 0.0), stucco)
	for side in [-1.0, 1.0]:
		var s: float = float(side)
		var eave: MeshInstance3D = world.box(parent, Vector3(size.x + 0.8, 0.34, size.z * 0.58),
			at + Vector3(0.0, size.y + 0.55, s * size.z * 0.26), roof)
		eave.rotation.x = s * 0.30
	world.box(parent, Vector3(size.x * 0.45, 1.55, 0.16), at + Vector3(0.0, size.y * 0.55, size.z * 0.52), Palette.LANTERN, true)

func _windmill(parent: Node3D, at: Vector3) -> void:
	world.barrel(parent, 1.25, 2.2, 13.0, at + Vector3(0.0, 6.5, 0.0), LIME, 10)
	world.barrel(parent, 1.45, 0.3, 2.4, at + Vector3(0.0, 13.8, 0.0), BRICK, 10)
	var rotor := Node3D.new()
	rotor.position = at + Vector3(0.0, 11.4, 1.9)
	parent.add_child(rotor)
	for bi in 4:
		var blade: MeshInstance3D = world.box(rotor, Vector3(0.95, 6.6, 0.14), Vector3.ZERO, Palette.SAIL)
		blade.rotation.z = float(bi) * PI * 0.5
		blade.position = Vector3(-sin(blade.rotation.z), cos(blade.rotation.z), 0.0) * 3.4
	rotors.append(rotor)

func _build_wrens_crown_village_and_strip() -> void:
	# Wren's Crown Village & Hilltop Airstrip atop Outer Peaks flat green mesa (238, 112.0, -468)
	var af := Vector3(238.0, 112.2, -468.0)
	# Flush hilltop STOL strip (no collider snag; flight.gd handles smooth amphibious runway landing!)
	world.box(self, Vector3(72.0, 0.50, 16.0), af, SOOT.lightened(0.10))
	for end_x in [-30.0, 30.0]:
		var ex: float = float(end_x)
		for sz in [-4.8, -1.6, 1.6, 4.8]:
			world.box(self, Vector3(5.8, 0.12, 1.2), af + Vector3(ex, 0.30, float(sz)), Palette.SAIL)
	for cx in range(-20, 24, 10):
		world.box(self, Vector3(4.8, 0.12, 0.68), af + Vector3(float(cx), 0.30, 0.0), Palette.SAIL)
	for rx in range(-32, 36, 14):
		for side in [-1.0, 1.0]:
			world.box(self, Vector3(0.46, 0.52, 0.46), af + Vector3(float(rx), 0.65, float(side) * 8.8), Palette.LANTERN, true)
	# Control shack & rotating beacon on the north grass verge
	_cottage(self, af + Vector3(8.0, 0.1, -15.0), Vector3(11.0, 5.4, 8.5), LIME, COPPER)
	var bpost := Node3D.new()
	bpost.position = af + Vector3(18.0, 10.5, -14.0)
	add_child(bpost)
	world.barrel(self, 0.35, 0.55, 10.0, af + Vector3(18.0, 5.1, -14.0), IRON, 8)
	world.box(bpost, Vector3(1.2, 1.0, 1.2), Vector3.ZERO, Palette.LANTERN, true)
	world.box(bpost, Vector3(3.4, 0.22, 0.22), Vector3(0.0, 0.72, 0.0), BRICK)
	beacons.append(bpost)
	# Cozy hillside cottages & windmill crowning the mesa rim
	for cspec in [
		[Vector3(-22.0, 0.1, -16.0), Vector3(10.0, 5.2, 8.0), LIME, BRICK],
		[Vector3(-8.0, 0.1, -18.0), Vector3(9.5, 6.0, 8.0), BRICK, SLATE],
		[Vector3(-18.0, 0.1, 15.0), Vector3(10.5, 5.0, 8.0), LIME, COPPER],
		[Vector3(-3.0, 0.1, 16.0), Vector3(9.0, 5.6, 7.5), LIME.darkened(0.06), BRICK],
	]:
		_cottage(self, af + cspec[0], cspec[1], cspec[2], cspec[3])
	_windmill(self, af + Vector3(-31.0, 0.1, -11.0))
	var sign_w: Label3D = world.place_sign(af + Vector3(0.0, 13.5, -10.0), "WREN’S CROWN AIRSTRIP")
	sign_w.pixel_size = 0.030

func _build_lampwick_bluff_market() -> void:
	# Sunlit bluff market & coastal lighthouse atop Lampwick Shelf flat plateau (-208, 50.0, -748)
	var bluff := Vector3(-208.0, 50.2, -748.0)
	for cspec in [
		[Vector3(-12.0, 0.0, -4.0), Vector3(9.5, 4.8, 7.5), LIME, BRICK],
		[Vector3(2.0, 0.0, -6.0), Vector3(10.5, 5.4, 8.0), LIME.darkened(0.08), COPPER],
		[Vector3(-5.0, 0.0, 7.0), Vector3(9.0, 4.5, 7.0), BRICK, SLATE],
	]:
		_cottage(self, bluff + cspec[0], cspec[1], cspec[2], cspec[3])
	var lh := bluff + Vector3(13.0, 0.0, 5.0)
	world.barrel(self, 1.8, 2.8, 17.5, lh + Vector3(0.0, 8.8, 0.0), Palette.SAIL, 10)
	world.barrel(self, 2.1, 2.35, 3.6, lh + Vector3(0.0, 11.2, 0.0), Palette.VERMILION, 10)
	world.barrel(self, 2.4, 2.4, 0.9, lh + Vector3(0.0, 17.6, 0.0), IRON, 10)
	var lb := Node3D.new()
	lb.position = lh + Vector3(0.0, 19.2, 0.0)
	add_child(lb)
	world.box(lb, Vector3(1.8, 1.8, 1.8), Vector3.ZERO, Palette.LANTERN, true)
	beacons.append(lb)

func _build_sculpted_cave(where: Vector3, heading_y: float, width: float, height: float, depth: float, caption: String) -> void:
	var cave := Node3D.new()
	cave.position = where
	cave.rotation.y = heading_y
	add_child(cave)
	var half_w := width * 0.5
	var arch_count := 9
	for i in arch_count:
		var t := float(i) / float(arch_count - 1)
		var ang := lerpf(PI, 0.0, t)
		var rx := cos(ang) * (half_w + 6.5)
		var ry := sin(ang) * (height + 5.5)
		var cs := Vector3(lerpf(6.2, 7.8, sin(t * PI)), lerpf(7.2, 5.2, sin(t * PI)), lerpf(9.5, 12.0, sin(t * PI)))
		_crag(cave, i, Vector3(rx, ry, -depth * 0.16), cs, Vector3(0.08 * sin(float(i)), float(i) * 0.8, ang - PI * 0.5))
		_crag(cave, i + 2, Vector3(rx * 1.15, ry * 1.12 + 2.0, -depth * 0.36), cs * Vector3(1.18, 1.15, 1.3), Vector3(-0.08, float(i) * 1.1, (ang - PI * 0.5) * 0.6))
	for side in [-1.0, 1.0]:
		var s: float = float(side)
		var scol := BoxShape3D.new()
		scol.size = Vector3(5.5, height + 5.0, depth * 0.80)
		Contact.solid(cave, scol, Vector3(s * (half_w + 3.8), height * 0.45, -depth * 0.40), Contact.LAYER)
		world.box(cave, Vector3(2.0, 0.42, depth * 0.68), Vector3(s * (half_w - 1.3), 1.3, -depth * 0.42), Palette.TIMBER)
		for lz in [-2.5, -depth * 0.45]:
			world.barrel(cave, 0.11, 0.15, 2.6, Vector3(s * (half_w - 1.3), 2.6, float(lz)), IRON, 6)
			world.box(cave, Vector3(0.50, 0.58, 0.50), Vector3(s * (half_w - 1.3), 4.1, float(lz)), Palette.LANTERN, true)
	var rcol := BoxShape3D.new()
	rcol.size = Vector3(width + 10.0, 6.0, depth * 0.80)
	Contact.solid(cave, rcol, Vector3(0.0, height + 3.2, -depth * 0.40), Contact.LAYER)
	world.box(cave, Vector3(width + 4.0, height + 5.0, 4.0), Vector3(0.0, height * 0.45, -depth * 0.84), Color("#0e171a"))
	var glow := OmniLight3D.new()
	glow.light_color = Palette.LANTERN
	glow.light_energy = 2.8
	glow.omni_range = width * 1.5
	glow.position = Vector3(0.0, height * 0.52, -depth * 0.42)
	cave.add_child(glow)
	world.box(cave, Vector3(0.75, 0.85, 0.75), Vector3(0.0, height - 0.8, 1.0), Palette.LANTERN, true)
	if not caption.is_empty():
		var csign: Label3D = world.place_sign(where + Vector3(0.0, height + 7.5, 0.0), caption)
		csign.pixel_size = 0.022

func _build_archipelago_sea_caves() -> void:
	# 1. Wren's Smuggler Sea-Cave tucked cleanly into the south face of Grotto Outer Rampart (112 m from Iona's slip!)
	_build_sculpted_cave(Vector3(172.0, 0.0, -243.0), 0.0, 19.0, 13.5, 24.0, "WREN’S SMUGGLER CAVE")
	# 2. Bellwater Sea-Cave Grotto carved into the eastern Bellwater bluff (open cove mouth outside TERRAIN!)
	_build_sculpted_cave(Vector3(238.0, 0.0, -1835.0), -PI * 0.5, 22.0, 15.5, 28.0, "BELLWATER SEA-CAVE")

func _build_modular_mesa_bases() -> void:
	for s in CrownBases.SITES:
		var sid := str(s["id"])
		var pos: Vector3 = s["pos"]
		var half: Vector2 = s["half"]
		var root_node := Node3D.new()
		root_node.name = "MesaBase_" + sid
		root_node.position = pos
		add_child(root_node)

		# Open survey marker on Kettle Rim & Bellwater Bluff (Kiln NW Mesa already has one in kiln_bay.gd)
		if sid != "kiln_nw_mesa":
			world.box(root_node, Vector3(half.x * 1.15, 0.35, half.y * 1.25), Vector3.ZERO, Palette.TIMBER.darkened(0.10))
			for sx in [-half.x * 0.48, half.x * 0.48]:
				for sz in [-half.y * 0.52, half.y * 0.52]:
					world.barrel(root_node, 0.16, 0.22, 3.0, Vector3(float(sx), 1.6, float(sz)), IRON, 6)
					world.box(root_node, Vector3(0.58, 0.62, 0.58), Vector3(float(sx), 3.4, float(sz)), Palette.LANTERN, true)

		var lbl: Label3D = world.place_sign(pos + Vector3(0.0, 12.0, 0.0), "%s · OPEN BASE SITE" % str(s["name"]).to_upper())
		lbl.pixel_size = 0.028

		# --- TIER 1: Graded & Lit Hilltop Airstrip Pad ---
		var pad_g := Node3D.new()
		pad_g.name = "Pad"
		root_node.add_child(pad_g)
		var strip_len := half.x * 1.85
		world.box(pad_g, Vector3(strip_len, 0.48, 17.0), Vector3(0.0, 0.15, 0.0), SOOT.lightened(0.09))
		for end_x in [-strip_len * 0.42, strip_len * 0.42]:
			for sz in [-5.0, -1.7, 1.7, 5.0]:
				world.box(pad_g, Vector3(5.6, 0.12, 1.2), Vector3(float(end_x), 0.44, float(sz)), Palette.SAIL)
		for cx in [-16.0, 0.0, 16.0]:
			world.box(pad_g, Vector3(5.2, 0.12, 0.70), Vector3(float(cx), 0.44, 0.0), Palette.SAIL)
		for rx in [-strip_len * 0.44, -strip_len * 0.15, strip_len * 0.15, strip_len * 0.44]:
			for side in [-1.0, 1.0]:
				world.box(pad_g, Vector3(0.50, 0.56, 0.50), Vector3(float(rx), 0.72, float(side) * 9.4), Palette.LANTERN, true)
		# Windsock pole on the threshold verge
		world.barrel(pad_g, 0.14, 0.20, 7.2, Vector3(strip_len * 0.42, 3.6, -11.5), IRON, 6)
		var sock: MeshInstance3D = world.barrel(pad_g, 0.22, 0.58, 3.2, Vector3(strip_len * 0.42 + 1.6, 6.7, -11.5), Palette.VERMILION, 8)
		sock.rotation.z = PI * 0.5

		# --- TIER 2: Cliff-Top Hangar & Workshop ---
		var hangar_g := Node3D.new()
		hangar_g.name = "Hangar"
		root_node.add_child(hangar_g)
		var hp := Vector3(-10.0, 0.15, -18.5)
		world.box(hangar_g, Vector3(21.0, 9.0, 14.5), hp + Vector3(0.0, 4.5, 0.0), LIME)
		world.box(hangar_g, Vector3(22.6, 1.1, 16.0), hp + Vector3(0.0, 9.4, 0.0), COPPER)
		world.box(hangar_g, Vector3(13.0, 6.2, 0.24), hp + Vector3(0.0, 3.4, 7.35), Palette.LANTERN, true)
		for di in 3:
			world.barrel(hangar_g, 0.55, 0.55, 1.5, hp + Vector3(12.2, 0.9, -2.5 + float(di) * 2.2), BRICK, 8)

		# --- TIER 3: Crown Airship Mooring Mast ---
		var mast_g := Node3D.new()
		mast_g.name = "Mast"
		root_node.add_child(mast_g)
		var mp := Vector3(15.0, 0.15, -18.5)
		var mbase: MeshInstance3D = world.barrel(mast_g, 2.8, 4.4, 22.0, mp + Vector3(0.0, 11.0, 0.0), SOOT, 10)
		mbase.material_override = _masonry_mat
		world.barrel(mast_g, 3.5, 3.5, 1.6, mp + Vector3(0.0, 22.2, 0.0), LIME.darkened(0.15), 10)
		world.barrel(mast_g, 1.3, 2.2, 14.0, mp + Vector3(0.0, 29.8, 0.0), IRON, 10)
		world.barrel(mast_g, 2.4, 2.4, 1.4, mp + Vector3(0.0, 34.0, 0.0), COPPER, 10)
		world.box(mast_g, Vector3(4.8, 1.8, 9.5), mp + Vector3(0.0, 36.8, 3.0), BRICK)
		var m_beac := Node3D.new()
		m_beac.position = mp + Vector3(0.0, 39.2, 5.5)
		mast_g.add_child(m_beac)
		world.box(m_beac, Vector3(2.2, 2.2, 2.2), Vector3.ZERO, Palette.LANTERN, true)
		beacons.append(m_beac)

		# --- TIER 4: Cliffside Settlement & Windmill Quarter ---
		var town_g := Node3D.new()
		town_g.name = "Town"
		root_node.add_child(town_g)
		for tspec in [
			[Vector3(-22.0, 0.15, 15.5), Vector3(10.5, 5.6, 8.2), LIME, BRICK],
			[Vector3(-8.5, 0.15, 16.5), Vector3(10.0, 6.8, 8.0), BRICK, SLATE],
			[Vector3(5.0, 0.15, 16.0), Vector3(11.0, 5.4, 8.5), LIME, COPPER],
			[Vector3(18.5, 0.15, 15.5), Vector3(9.5, 6.2, 7.8), LIME.darkened(0.06), BRICK],
			[Vector3(-26.0, 0.15, -15.5), Vector3(9.0, 5.2, 7.5), BRICK, COPPER],
		]:
			_cottage(town_g, tspec[0], tspec[1], tspec[2], tspec[3])
		_windmill(town_g, Vector3(-30.0, 0.15, 12.0))

		site_groups[sid] = {
			"pad": pad_g,
			"hangar": hangar_g,
			"mast": mast_g,
			"town": town_g,
			"label": lbl,
			"name": str(s["name"]),
		}

func _build_cave_chart_buoys() -> void:
	for c in CrownBases.SEA_CAVES:
		var cid := str(c["id"])
		var b_root := Node3D.new()
		b_root.name = "CaveBuoy_" + cid
		b_root.position = c["pos"]
		add_child(b_root)
		world.barrel(b_root, 0.72, 1.05, 1.25, Vector3(0.0, 0.15, 0.0), Color("#cfa04e"), 10)
		world.barrel(b_root, 0.14, 0.20, 2.8, Vector3(0.0, 1.65, 0.0), IRON, 8)
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = Palette.LANTERN
		lmat.emission_enabled = true
		lmat.emission = Palette.LANTERN
		lmat.emission_energy_multiplier = 2.0
		var box_m := BoxMesh.new()
		box_m.size = Vector3(0.82, 0.90, 0.82)
		var lens := MeshInstance3D.new()
		lens.mesh = box_m
		lens.material_override = lmat
		lens.position = Vector3(0.0, 3.3, 0.0)
		b_root.add_child(lens)
		cave_buoys[cid] = {"root": b_root, "mat": lmat, "base_y": float(c["pos"].y)}

func sync(bases: CrownBases, clock: float) -> void:
	for ri in rotors.size():
		rotors[ri].rotation.z = clock * (0.46 + float(ri % 3) * 0.08)
	for bi in beacons.size():
		beacons[bi].rotation.y = clock * (1.2 + float(bi % 2) * 0.25)
	for sid_v in site_groups:
		var sid: String = str(sid_v)
		var g: Dictionary = site_groups[sid]
		var pad_on := bases.has_tier(sid, "pad")
		var hangar_on := bases.has_tier(sid, "hangar")
		var mast_on := bases.has_tier(sid, "mast")
		var town_on := bases.has_tier(sid, "town")
		(g["pad"] as Node3D).visible = pad_on
		(g["hangar"] as Node3D).visible = hangar_on
		(g["mast"] as Node3D).visible = mast_on
		(g["town"] as Node3D).visible = town_on
		var lbl := g["label"] as Label3D
		var count := bases.site_tier_count(sid)
		if count == 0:
			lbl.text = "%s · OPEN BASE SITE" % str(g["name"]).to_upper()
		elif count < 4:
			lbl.text = "%s · BASE TIER %d/4" % [str(g["name"]).to_upper(), count]
		else:
			lbl.text = "%s · CROWN OUTPOST" % str(g["name"]).to_upper()
	for cid_v in cave_buoys:
		var cid: String = str(cid_v)
		var cb: Dictionary = cave_buoys[cid]
		var b_root := cb["root"] as Node3D
		b_root.position.y = float(cb["base_y"]) + sin(clock * 2.4 + float(cid.length())) * 0.16
		var charted: bool = cid in bases.charted_caves
		var lmat := cb["mat"] as StandardMaterial3D
		var col := COPPER if charted else Palette.LANTERN
		lmat.albedo_color = col
		lmat.emission = col
		lmat.emission_energy_multiplier = 0.85 if charted else (1.8 + 0.5 * sin(clock * 3.8))
