extends Node3D
## First Light Bay: the player's derelict home cove (harbour-builder pivot, sprint S0).
## A north-facing horseshoe of basalt mesas with a sea-cave nook in the back cliff, a sand beach,
## a rotting timber wharf with a T-head, a collapsed shack and fuel shed, a beached skiff, a leaning
## derelict crane, drowned pilings, and piles of driftwood and scrap waiting to be salvaged (P3).
## Everything is authored in local metres around CENTER; walkable surfaces are exposed as rectangles
## so the on-foot controller can stand on the beach and wharf but never wander into the sea.

const Archipelago = preload("res://game/terrain/archipelago.gd")
const TerrainStamp = preload("res://game/terrain/terrain_stamp.gd")
const LivingWorld = preload("res://game/living_world.gd")
const Contact = preload("res://game/shore_contact.gd")
const Palette = preload("res://game/palette.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")

const CENTER := Vector3(-320.0, 0.0, 620.0)
## Battered seaplane moors on the east side of the wharf's T-head, nose out to sea (yaw 0 = north).
const MOORING := CENTER + Vector3(15.2, 0.9, 9.5)
const MOORING_YAW := 0.0
## Weathered utility Harbour Skiff moors on the sheltered west flank of the wharf, cleanly clear of the T-head corner.
const SKIFF_MOORING := CENTER + Vector3(-7.8, 0.0, 17.8)
const SKIFF_MOORING_YAW := -0.35
## New saves start on foot at the head of the wharf, facing the beach salvage.
const FOOT_SPAWN := CENTER + Vector3(-0.6, 1.05, 31.0)
const FOOT_SPAWN_YAW := PI
const SALVAGE_CHARGES := 4
const TIDE_RACK_ID := "bay_tide_rack"
const TIDE_RACK_LOCAL := Vector3(22.0, 1.25, 59.5)
const TIDE_RACK_POS := CENTER + TIDE_RACK_LOCAL
const TIDE_CYCLE_S := 90.0
const TIDE_RACK_CAP := 6
const BEACH_Y := 1.25
const DECK_Y := 1.05
const LOOKOUT_Y := 10.6
const BEACH_CENTER_Z := 74.0
const BEACH_FLAT_RX := 44.0
const BEACH_FLAT_RZ := 17.2
const WADE_MIN_Y := -0.58
## Walkable flat surfaces in local XZ: [min_x, max_x, min_z, max_z, floor_y, name, is_ellipse].
## Note: First Light Beach is now backed by the continuous heightfield `beach_height_at(lx, lz)`
## so dry terrace, foreshore slope, and shallow wading floor match the visual sand mesh to 0.00 m.
const SURFACES := [
	[-44.0, 44.0, 56.8, 91.2, BEACH_Y, "First Light Beach", true],
	[-2.2, 2.2, 8.0, 54.0, DECK_Y, "Old Wharf", false],
	[-6.5, 6.5, 5.5, 13.5, DECK_Y, "Wharf T-Head", false],
	[7.5, 16.5, 85.4, 92.8, LOOKOUT_Y, "Cliff Lookout", false],
	[30.4, 34.8, 79.4, 83.4, 4.4, "Switchback Lower Landing", false],
	[23.8, 28.4, 85.0, 89.2, 7.5, "Switchback Upper Landing", false],
]

## Walkable sloped timber switchback ramps: each segment connects a -> b in local coords with half-width hw.
const SWITCHBACK_RAMPS := [
	{"a": Vector3(24.5, BEACH_Y, 76.2), "b": Vector3(31.2, 4.4, 80.6), "hw": 1.75, "name": "Bluff Switchback (Lower)"},
	{"a": Vector3(31.4, 4.4, 82.2), "b": Vector3(26.2, 7.5, 86.2), "hw": 1.75, "name": "Bluff Switchback (Mid)"},
	{"a": Vector3(24.6, 7.5, 87.4), "b": Vector3(17.8, LOOKOUT_Y, 89.2), "hw": 1.75, "name": "Bluff Switchback (Upper)"},
]

## Physical ladders and cargo rope nets: world-space specs queried by PilotWalk.
const CLIMBABLES := [
	{
		"id": "wharf_sea_ladder",
		"kind": "ladder",
		"label": "Wharf Sea Ladder",
		"pos": CENTER + Vector3(-6.62, 0.0, 9.5),
		"facing_yaw": -PI * 0.5,
		"bottom_y": -0.35,
		"top_y": DECK_Y,
		"top_exit": CENTER + Vector3(-5.3, DECK_Y, 9.5),
		"bottom_exit": CENTER + Vector3(-7.7, -0.35, 9.5),
		"reach": 2.4,
	},
	{
		"id": "cliff_rope_net",
		"kind": "net",
		"label": "Cliff Cargo Net",
		"pos": CENTER + Vector3(12.0, 0.0, 84.95),
		"facing_yaw": PI,
		"bottom_y": BEACH_Y,
		"top_y": LOOKOUT_Y,
		"top_exit": CENTER + Vector3(12.0, LOOKOUT_Y, 86.4),
		"bottom_exit": CENTER + Vector3(12.0, BEACH_Y, 83.2),
		"reach": 2.8,
	},
]

var salvage_piles: Array[Node3D] = []
var salvage_nodes: Array[Dictionary] = []
var carry_crates: Array[Dictionary] = []
var tide_rack_node: Node3D
var tide_rack_bundles: Array[Node3D] = []
var tide_rack_label: Label3D

## Starter snap sockets around Old Wharf, Wharf T-Head, and First Light Beach plots (Sprint P2).
const STARTER_SOCKETS := [
	{"offset": Vector3(-6.5, DECK_Y, 11.5), "dir": Vector3(-1.0, 0.0, 0.0), "accepts": ["dock", "walkway", "bridge", "piling"]},
	{"offset": Vector3(6.5, DECK_Y, 11.5), "dir": Vector3(1.0, 0.0, 0.0), "accepts": ["dock", "walkway", "bridge", "piling"]},
	{"offset": Vector3(0.0, DECK_Y, 5.5), "dir": Vector3(0.0, 0.0, -1.0), "accepts": ["dock", "walkway", "piling"]},
	{"offset": Vector3(-2.2, DECK_Y, 24.0), "dir": Vector3(-1.0, 0.0, 0.0), "accepts": ["dock", "walkway", "bridge", "piling"]},
	{"offset": Vector3(2.2, DECK_Y, 24.0), "dir": Vector3(1.0, 0.0, 0.0), "accepts": ["dock", "walkway", "bridge", "piling"]},
	{"offset": Vector3(-2.2, DECK_Y, 36.0), "dir": Vector3(-1.0, 0.0, 0.0), "accepts": ["dock", "walkway", "bridge", "piling"]},
	{"offset": Vector3(2.2, DECK_Y, 36.0), "dir": Vector3(1.0, 0.0, 0.0), "accepts": ["dock", "walkway", "bridge", "piling"]},
	{"offset": Vector3(-2.2, DECK_Y, 48.0), "dir": Vector3(-1.0, 0.0, 0.0), "accepts": ["dock", "walkway", "piling"]},
	{"offset": Vector3(2.2, DECK_Y, 48.0), "dir": Vector3(1.0, 0.0, 0.0), "accepts": ["dock", "walkway", "piling"]},
	{"offset": Vector3(0.0, DECK_Y, 52.0), "dir": Vector3(0.0, 0.0, 1.0), "accepts": ["dock", "walkway"]},
	{"offset": Vector3(-10.0, BEACH_Y, 64.0), "dir": Vector3(0.0, 1.0, 0.0), "accepts": ["workbench", "building", "shelter", "rig_mount"]},
	{"offset": Vector3(10.0, BEACH_Y, 64.0), "dir": Vector3(0.0, 1.0, 0.0), "accepts": ["workbench", "building", "shelter", "rig_mount"]},
]
var _builder: Node3D
var _timber: ShaderMaterial
var _timber_dark: ShaderMaterial
var _rust: Material
var _sand: Material
var _glass_dead: StandardMaterial3D
var _glass_lit: StandardMaterial3D
var _rope: StandardMaterial3D
var _wharf_lanterns: Array[MeshInstance3D] = []
var _tier1_group: Node3D
var _tier2_group: Node3D
var _tier3_group: Node3D
var _tier4_group: Node3D
var _loading_edge_group: Node3D
var _active_tier := "derelict_cove"
var _weather_flag_hi: MeshInstance3D
var _weather_flag_lo: MeshInstance3D
var _weather_flag_lbl: Label3D
var _weather_flag_piv: Node3D
var _dry_shelter_node: Node3D
var _settled_awnings_root: Node3D
var _cottage_awning_node: Node3D

static var extra_surfaces: Array = []   ## Dynamically stamped clifftop / terrace walkable rectangles (W1+)
static var extra_sockets: Array = []    ## Dynamically stamped clifftop / terrace build sockets (W1+)

static func _inside_surface(lp: Vector3, s: Array) -> bool:
	if lp.x < float(s[0]) or lp.x > float(s[1]) or lp.z < float(s[2]) or lp.z > float(s[3]):
		return false
	if s.size() > 6 and bool(s[6]):
		var cx := (float(s[0]) + float(s[1])) * 0.5
		var cz := (float(s[2]) + float(s[3])) * 0.5
		var rx := (float(s[1]) - float(s[0])) * 0.5
		var rz := (float(s[3]) - float(s[2])) * 0.5
		var nx := (lp.x - cx) / maxf(rx, 0.1)
		var nz := (lp.z - cz) / maxf(rz, 0.1)
		return nx * nx + nz * nz <= 1.0
	return true

static func _switchback_floor(lp: Vector3, near_y := -9999.0) -> Dictionary:
	var best_y := -1000.0
	var best_name := ""
	for r in SWITCHBACK_RAMPS:
		var a: Vector3 = r["a"]
		var b: Vector3 = r["b"]
		var hw: float = float(r["hw"])
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var len_sq := ab.length_squared()
		if len_sq < 0.01:
			continue
		var ap := Vector2(lp.x - a.x, lp.z - a.z)
		var t := ap.dot(ab) / len_sq
		if t < -0.10 or t > 1.10:
			continue
		var tc := clampf(t, 0.0, 1.0)
		var proj := Vector2(a.x, a.z) + ab * tc
		var perp := Vector2(lp.x - proj.x, lp.z - proj.y).length()
		if perp > hw:
			continue
		var sy := lerpf(a.y, b.y, tc)
		if near_y > -5000.0 and absf(sy - near_y) > 2.1:
			continue
		if sy > best_y:
			best_y = sy
			best_name = str(r["name"])
	return {"y": best_y, "name": best_name}

## Single deterministic unit extraction order for one charge of any salvage pile (shared by hand, cable & crew).
static func pile_charge_units(yield_dict: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if yield_dict.is_empty():
		return out
	var keys := ["driftwood", "scrap", "rope", "brass", "planks", "fittings", "caldera_silk", "volcanic_ore"]
	var rem: Dictionary = {}
	var max_amt := 0
	for k in keys:
		if yield_dict.has(k) and int(yield_dict[k]) > 0:
			rem[k] = int(yield_dict[k])
			max_amt = maxi(max_amt, int(yield_dict[k]))
	for _round in max_amt:
		for k in keys:
			if int(rem.get(k, 0)) > 0:
				out.append(k)
				rem[k] = int(rem[k]) - 1
	return out

## Single mathematical source of truth for First Light Bay's sculpted sandy beach, sloping foreshore,
## shallow wading shelf, and rear coastal land bridge tying cleanly into Back Cliff & Overlook Plateaus.
## Shared identically by the visual ArrayMesh, the physics ConcavePolygonShape3D collider, and PilotWalk.
static func beach_height_at(lx: float, lz: float) -> float:
	var dx := lx / BEACH_FLAT_RX
	var dz := (lz - BEACH_CENTER_Z) / BEACH_FLAT_RZ
	var r := sqrt(dx * dx + dz * dz)
	var ang := atan2(lz - BEACH_CENTER_Z, lx)
	var wobble := (sin(ang * 3.0 + 0.6) * 0.022 + cos(ang * 5.0 - 0.9) * 0.014) * smoothstep(1.0, 1.18, r)
	var re := maxf(0.0, r + wobble)
	var front_h := -2.40
	if re <= 1.0:
		front_h = BEACH_Y
	elif re <= 1.26:
		var t_dry := (re - 1.0) / 0.26
		front_h = lerpf(BEACH_Y, 0.0, smoothstep(0.0, 1.0, t_dry))
	elif re <= 1.44:
		var t_wade := (re - 1.26) / 0.18
		front_h = lerpf(0.0, -0.72, t_wade)
	elif re <= 1.64:
		var t_drop := (re - 1.44) / 0.20
		front_h = lerpf(-0.72, -2.40, smoothstep(0.0, 1.0, t_drop))

	# Rear coastal berm & flank talus tie-in (lz > 72) eliminating the water moat behind First Light Beach
	var rear_h := -2.40
	if lz > 70.0 and absf(lx) < 92.0:
		var z_in := smoothstep(72.0, 84.0, lz) * (1.0 - smoothstep(126.0, 142.0, lz))
		var x_in := 1.0 - smoothstep(56.0, 88.0, absf(lx))
		var berm := z_in * x_in
		if berm > 0.001:
			var dune_rise := smoothstep(90.5, 130.0, lz) * 5.6
			rear_h = lerpf(-2.40, BEACH_Y + dune_rise, berm)

	return maxf(front_h, rear_h)

## Sloped timber beach abutment ramp connecting Old Wharf (z=53.5, DECK_Y=1.05) to Beach (z=58.2, BEACH_Y=1.25).
static func _wharf_ramp_floor(lp: Vector3) -> float:
	if absf(lp.x) <= 2.3 and lp.z >= 53.3 and lp.z <= 58.4:
		var t := clampf((lp.z - 53.5) / 4.7, 0.0, 1.0)
		return lerpf(DECK_Y, BEACH_Y, t)
	return -1000.0

## Leeward stone fish steps descending cleanly on the foreshore at sx = +/-12 (z=58.2 -> 52.8).
static func _fish_steps_floor(lp: Vector3) -> float:
	if lp.z >= 52.4 and lp.z <= 58.6:
		if absf(lp.x - 11.5) <= 2.3 or absf(lp.x + 12.0) <= 2.3:
			var t := clampf((58.2 - lp.z) / 5.4, 0.0, 1.0)
			return maxf(lerpf(BEACH_Y, 0.04, t), beach_height_at(lp.x, lp.z))
	return -1000.0

## Returns the continuous beach/foreshore floor Y at `world_pos` down to `min_y` (default 0.0 dry sand,
## or WADE_MIN_Y = -0.58 when `include_wade` is true), or -1000 outside First Light Cove.
static func beach_walk_floor(world_pos: Vector3, include_wade := false) -> float:
	var lp := world_pos - CENTER
	if absf(lp.x) > 84.0 or lp.z < 42.0 or lp.z > 96.0:
		return -1000.0
	var h := beach_height_at(lp.x, lp.z)
	var min_h := WADE_MIN_Y if include_wade else 0.02
	if h < min_h or h > BEACH_Y + 1.45:
		return -1000.0
	return h

## Returns the floor height of the walkable surface under `world_pos`, or -1000 when off every surface.
static func walkable_floor(world_pos: Vector3, include_wade := false) -> float:
	var lp := world_pos - CENTER
	var best := beach_walk_floor(world_pos, include_wade)
	best = maxf(best, _wharf_ramp_floor(lp))
	best = maxf(best, _fish_steps_floor(lp))
	for s in SURFACES:
		if _inside_surface(lp, s):
			best = maxf(best, float(s[4]))
	for s in extra_surfaces:
		if _inside_surface(lp, s):
			best = maxf(best, float(s[4]))
	var sb := _switchback_floor(lp)
	best = maxf(best, float(sb["y"]))
	return best

static func surface_name(world_pos: Vector3) -> String:
	var lp := world_pos - CENTER
	var sb := _switchback_floor(lp)
	if float(sb["y"]) > -100.0:
		return str(sb["name"])
	if _wharf_ramp_floor(lp) > -100.0:
		return "Old Wharf Beach Ramp"
	if _fish_steps_floor(lp) > -100.0:
		return "First Light Fish Steps"
	for s in SURFACES:
		if _inside_surface(lp, s):
			return str(s[5])
	for s in extra_surfaces:
		if _inside_surface(lp, s):
			return str(s[5])
	var bh := beach_walk_floor(world_pos, true)
	if bh > -100.0:
		return "First Light Shallows" if bh < 0.12 else "First Light Beach"
	return ""

## Closest guaranteed-walkable dry point to a craft afloat nearby (for stepping ashore), or an empty dictionary.
static func nearest_step_ashore(craft_pos: Vector3, reach := 16.0) -> Dictionary:
	var best := {}
	var best_d := reach
	var lp := craft_pos - CENTER
	# 1. Check rectangular docks / wharf T-Head (excluding elliptical beach so corners never return open water!)
	for s in SURFACES:
		if float(s[4]) > 3.0 or (s.size() > 6 and bool(s[6])):
			continue
		var cx := clampf(lp.x, float(s[0]) + 0.6, float(s[1]) - 0.6)
		var cz := clampf(lp.z, float(s[2]) + 0.6, float(s[3]) - 0.6)
		var p := CENTER + Vector3(cx, float(s[4]), cz)
		var d := Vector2(p.x - craft_pos.x, p.z - craft_pos.z).length()
		if d < best_d:
			best_d = d
			best = {"pos": p, "name": str(s[5]), "distance": d}
	# 2. Check sculpted curved First Light Beach dry foreshore (along radial line toward beach bowl center)
	if absf(lp.x) <= 72.0 and lp.z >= 32.0 and lp.z <= 96.0:
		var ang := atan2(lp.z - BEACH_CENTER_Z, lp.x)
		# Step inward along ray from water until dry foreshore (h >= 0.45 m) is found
		var found_p := Vector3.ZERO
		var found := false
		for si in 24:
			var r_try := lerpf(1.22, 0.90, float(si) / 23.0)
			var tx := cos(ang) * BEACH_FLAT_RX * r_try
			var tz := BEACH_CENTER_Z + sin(ang) * BEACH_FLAT_RZ * r_try
			if tz > 89.0:
				continue
			var th := beach_height_at(tx, tz)
			if th >= 0.48 and th <= BEACH_Y + 0.05:
				found_p = CENTER + Vector3(tx, th, tz)
				found = true
				break
		if found:
			var db := Vector2(found_p.x - craft_pos.x, found_p.z - craft_pos.z).length()
			if db < best_d:
				best_d = db
				best = {"pos": found_p, "name": "First Light Beach", "distance": db}
	return best

## Legacy helper kept for compatibility: true on the sloping First Light foreshore & wading shallows.
static func beach_swim_exit(world_pos: Vector3) -> bool:
	var lp := world_pos - CENTER
	if absf(lp.x) > 76.0 or lp.z < 42.0 or lp.z > 90.0:
		return false
	var h := beach_height_at(lp.x, lp.z)
	return h >= WADE_MIN_Y - 0.18 and h < BEACH_Y - 0.02

## Checks if a floor height matches current player altitude so standing beneath Cliff Lookout never snaps up,
## and wading in shallows (player_y <= 0.15) never pops +1.4 m upward through the underside of Old Wharf.
static func walkable_floor_near(world_pos: Vector3, player_y: float, include_wade := false) -> float:
	var lp := world_pos - CENTER
	var best := -1000.0
	var bh := beach_walk_floor(world_pos, include_wade)
	if bh > -100.0 and absf(bh - player_y) <= 2.1:
		best = maxf(best, bh)
	var wr := _wharf_ramp_floor(lp)
	if wr > -100.0 and absf(wr - player_y) <= 2.1 and (player_y > 0.15 or wr <= player_y + 0.55):
		best = maxf(best, wr)
	var fs := _fish_steps_floor(lp)
	if fs > -100.0 and absf(fs - player_y) <= 2.1 and (player_y > 0.15 or fs <= player_y + 0.55):
		best = maxf(best, fs)
	for arr in [SURFACES, extra_surfaces]:
		for s in arr:
			var sy := float(s[4])
			if absf(sy - player_y) > 2.1:
				continue
			if player_y <= 0.15 and sy > player_y + 0.55:
				continue
			if _inside_surface(lp, s):
				best = maxf(best, sy)
	var sb := _switchback_floor(lp, player_y)
	best = maxf(best, float(sb["y"]))
	return best

## Nearest climbable ladder/net within reach at bottom or top platform.
static func nearest_climbable(world_pos: Vector3) -> Dictionary:
	var best := {}
	var best_d := 999.0
	for c in CLIMBABLES:
		var p: Vector3 = c["pos"]
		var by := float(c["bottom_y"])
		var ty := float(c["top_y"])
		if world_pos.y < by - 1.4 or world_pos.y > ty + 1.6:
			continue
		var d := Vector2(world_pos.x - p.x, world_pos.z - p.z).length()
		if d <= float(c["reach"]) and d < best_d:
			best_d = d
			best = c
	return best

func _ready() -> void:
	name = "FirstLightBay"
	position = CENTER
	_timber = LivingWorld.make_timber_material(Color("#6b5340"), 0.74)
	_timber_dark = LivingWorld.make_timber_material(Color("#4a3a2c"), 0.86)
	_rust = _make_rust()
	_sand = _make_sand()
	_glass_dead = _std(Color("#3a4146"), 0.35)
	_glass_lit = StandardMaterial3D.new()
	_glass_lit.albedo_color = Color("#ffd479")
	_glass_lit.emission_enabled = true
	_glass_lit.emission = Color("#ffb347")
	_glass_lit.emission_energy_multiplier = 2.0
	_rope = _std(Color("#8a7350"), 0.92)
	_build_landmass()
	_build_beach()
	_build_wharf()
	_build_loading_edge()
	_build_apron_and_switchback()
	_build_ruins()
	_build_salvage_piles()
	_build_drowned_pilings()
	_build_sea_ladder()
	_build_cliff_lookout_and_net()
	_build_carry_crates()
	_build_sign()
	_build_bay_flora_and_dressing()
	_build_tier_props()
	set_tier_state("derelict_cove")

func _make_sand() -> Material:
	var nor := Archipelago._load_shared_tex("res://game/assets/textures/polyhaven/seaside_rock_nor_gl_1k.jpg")
	var rgh := Archipelago._load_shared_tex("res://game/assets/textures/polyhaven/seaside_rock_rough_1k.jpg")
	if nor != null and rgh != null:
		var sm := ShaderMaterial.new()
		sm.shader = preload("res://game/shaders/coastal_sand.gdshader")
		sm.set_shader_parameter("sand_normal", nor)
		sm.set_shader_parameter("sand_roughness", rgh)
		return sm
	return _std(Color("#d9c08c"), 0.95)

func _std(col: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _make_rust() -> Material:
	var nor := Archipelago._load_shared_tex("res://game/assets/textures/polyhaven/rusty_metal_sheet_nor_gl_1k.jpg")
	var rgh := Archipelago._load_shared_tex("res://game/assets/textures/polyhaven/rusty_metal_sheet_rough_1k.jpg")
	if nor != null and rgh != null:
		var sm := ShaderMaterial.new()
		sm.shader = preload("res://game/terrain/weathered_metal.gdshader")
		sm.set_shader_parameter("metal_normal", nor)
		sm.set_shader_parameter("metal_roughness", rgh)
		sm.set_shader_parameter("base_tint", Color("#7a4a30"))
		sm.set_shader_parameter("patina_tint", Color("#3d2a1e"))
		sm.set_shader_parameter("base_metallic", 0.45)
		sm.set_shader_parameter("base_roughness", 0.62)
		sm.set_shader_parameter("panel_scale", 0.6)
		sm.set_shader_parameter("patina_amount", 0.55)
		return sm
	return _std(Color("#7a4a30"), 0.7, 0.3)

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

func _cyl(parent: Node3D, rt: float, rb: float, h: float, pos: Vector3, m: Material, sides := 8, rot := Vector3.ZERO) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = sides
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _solid(sz: Vector3, pos: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = sz
	Contact.solid(self, shape, pos)

# ------------------------------------------------------------------------------------------------
func _build_landmass() -> void:
	extra_surfaces.clear()
	extra_sockets.clear()
	_builder = Archipelago.new()
	_builder.build_default = false
	_builder.name = "BayLandforms"
	add_child(_builder)
	var rock := Archipelago.shared_rock_material()
	# Towering sculpted headlands & multi-stepped cove cliffs framing First Light Bay (W1).
	# Carve a natural sea-cave alcove (nook_angle=0.0) into West Headland so WestCoveGrotto's mouth stays open for boats!
	_builder.mesa_landform("West Headland", Vector3(-142.0, -4.0, 18.0), Vector2(54.0, 76.0), 74.0, 0.9, 48, 20, 0.74, 0.36, 0.0, 0.34).material_override = rock
	_builder.mesa_landform("East Headland", Vector3(138.0, -4.0, 8.0), Vector2(52.0, 72.0), 88.0, 3.1, 48, 20, 0.70, 0.34).material_override = rock
	_builder.mesa_landform("Back Cliff", Vector3(0.0, -5.0, 152.0), Vector2(134.0, 48.0), 112.0, 1.7, 56, 22, 0.72, 0.34, -PI * 0.5, 0.32).material_override = rock

	# W1 TerrainStamp Showcase: dramatic Sea Arch fly-through gate + faceted Sea Stacks guarding harbor mouth
	TerrainStamp.build_sea_arch(self, "FirstLightArch", Vector3(92.0, 0.0, -108.0), 36.0, 28.0, 0.35, rock)
	TerrainStamp.build_sea_stack(_builder, self, "MouthStackWest", Vector3(-80.0, -3.0, -62.0), 10.5, 38.0, 4.4, rock)
	TerrainStamp.build_sea_stack(_builder, self, "MouthStackEast", Vector3(88.0, -3.0, -54.0), 8.5, 30.0, 2.2, rock)

	# Carved smuggler sea-cave nook along West Cove cliff base (facing East into cove water!)
	TerrainStamp.build_cave_mesa(self, "WestCoveGrotto", Vector3(-68.0, 0.0, 16.0), Vector2(16.0, 14.0), 26.0, PI * 0.5, rock)

	# W1 Buildable Cliff Plateaus: expand Lookout Shelf at y=10.6 m (kept west of Switchback Ramp 3!) + high Outpost Plateaus (y=24 m)!
	var shelf: Dictionary = TerrainStamp.build_cliff_shelf(self, "First Light Bluff Terrace", Vector3(11.5, 0.0, 93.2), Vector2(6.8, 6.0), LOOKOUT_Y, rock, true)
	extra_surfaces.append(shelf["surface"])
	for sk in shelf["sockets"]:
		extra_sockets.append(sk)

	var west_plat: Dictionary = TerrainStamp.build_plateau(self, CENTER, "West Overlook Plateau", Vector3(-62.0, 0.0, 82.0), Vector2(11.0, 10.0), 24.0, rock, Palette.SAGE, true)
	extra_surfaces.append(west_plat["surface"])
	for sk in west_plat["sockets"]:
		extra_sockets.append(sk)

	var east_plat: Dictionary = TerrainStamp.build_plateau(self, CENTER, "East Bluff Plateau", Vector3(64.0, 0.0, 76.0), Vector2(11.0, 10.0), 24.0, rock, Palette.SAGE, true)
	extra_surfaces.append(east_plat["surface"])
	for sk in east_plat["sockets"]:
		extra_sockets.append(sk)

func _build_beach() -> void:
	## Continuous single-source-of-truth procedural cove beach & rear coastal berm built directly
	## from `beach_height_at(lx, lz)`. Zero Sphere/Cylinder coplanar Z-fighting and exact 1:1
	## visual-to-physics-to-walkable match along the entire shoreline!
	var nx := 76
	var nz := 52
	var x_min := -88.0
	var x_max := 88.0
	var z_min := 38.0
	var z_max := 138.0
	var pts := PackedVector3Array()
	var nrms := PackedVector3Array()
	var uvs := PackedVector2Array()
	pts.resize((nx + 1) * (nz + 1))
	nrms.resize((nx + 1) * (nz + 1))
	uvs.resize((nx + 1) * (nz + 1))
	var eps := 0.85
	for iz in nz + 1:
		var tz := float(iz) / float(nz)
		var lz := lerpf(z_min, z_max, tz)
		for ix in nx + 1:
			var tx := float(ix) / float(nx)
			var lx := lerpf(x_min, x_max, tx)
			var h := beach_height_at(lx, lz)
			var idx := iz * (nx + 1) + ix
			pts[idx] = Vector3(lx, h, lz)
			var hx := beach_height_at(lx + eps, lz) - beach_height_at(lx - eps, lz)
			var hz := beach_height_at(lx, lz + eps) - beach_height_at(lx, lz - eps)
			nrms[idx] = Vector3(-hx, 2.0 * eps, -hz).normalized()
			uvs[idx] = Vector2(tx * 16.0, tz * 10.0)
	var indices := PackedInt32Array()
	for iz in nz:
		for ix in nx:
			var a := iz * (nx + 1) + ix
			var b := a + 1
			var c := a + (nx + 1)
			var d := c + 1
			# Skip completely flat deep seabed quads far offshore to keep triangle count lean
			var max_y := maxf(maxf(pts[a].y, pts[b].y), maxf(pts[c].y, pts[d].y))
			if max_y < -2.36:
				continue
			# Front-facing (+Y up) winding for Godot
			indices.append_array([a, b, c, b, d, c])
	# Stride-2 beach collider (38x26, <8mm height delta on smooth foreshore) cuts physics BVH build & sweeps 4x!
	var col_faces := PackedVector3Array()
	for iz in range(0, nz, 2):
		for ix in range(0, nx, 2):
			var a := iz * (nx + 1) + ix
			var b := a + 2
			var c := (iz + 2) * (nx + 1) + ix
			var d := c + 2
			var max_y := maxf(maxf(pts[a].y, pts[b].y), maxf(pts[c].y, pts[d].y))
			if max_y >= -0.30:
				col_faces.append_array([pts[a], pts[b], pts[c], pts[b], pts[d], pts[c]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pts
	arrays[Mesh.ARRAY_NORMAL] = nrms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var sand := MeshInstance3D.new()
	sand.name = "BeachSand"
	sand.mesh = mesh
	sand.material_override = _sand
	add_child(sand)
	var col_shape := ConcavePolygonShape3D.new()
	col_shape.set_faces(col_faces)
	col_shape.backface_collision = true
	Contact.solid(sand, col_shape, Vector3.ZERO, Contact.TERRAIN)

func _build_wharf() -> void:
	var wharf := Node3D.new()
	wharf.name = "OldWharf"
	add_child(wharf)
	# Pilings: some sound, some snapped or leaning.
	for zi in 12:
		var z := 52.0 - float(zi) * 4.0
		for sx in [-1.9, 1.9]:
			var snapped := (zi * 3 + int(sx > 0.0)) % 5 == 0
			var h := 1.2 if snapped else 4.2
			var lean := Vector3(0.06 * sin(float(zi) + sx), 0.0, 0.05 * cos(float(zi) * 1.7))
			_cyl(wharf, 0.22, 0.27, h, Vector3(float(sx), DECK_Y - 2.2 + h * 0.5, z), _timber_dark, 7, lean)
	# Deck planks running cleanly across cove water (z = 53.0..8.0) with rustic gaps.
	for pi in 46:
		var z := 53.0 - float(pi) * 1.0
		if pi % 9 == 4 or pi % 13 == 7:
			continue
		var warp := 0.03 * sin(float(pi) * 1.9)
		_box(wharf, Vector3(4.2, 0.12, 0.86), Vector3(0.0, DECK_Y - 0.06, z), _timber if pi % 3 else _timber_dark, Vector3(warp, 0.0, warp * 0.6))
	# Sloped timber beach abutment ramp joining Old Wharf (z=53.5, y=1.05) cleanly onto dry beach (z=58.2, y=1.25)
	var ramp_len := Vector2(4.9, BEACH_Y - DECK_Y).length()
	var ramp_pitch := -atan2(BEACH_Y - DECK_Y, 4.7)
	_box(wharf, Vector3(4.3, 0.18, ramp_len), Vector3(0.0, (DECK_Y + BEACH_Y) * 0.5 - 0.07, 55.85), _timber, Vector3(ramp_pitch, 0.0, 0.0))
	for rx_k in [-2.05, 2.05]:
		_box(wharf, Vector3(0.18, 0.22, ramp_len), Vector3(rx_k, (DECK_Y + BEACH_Y) * 0.5 + 0.04, 55.85), _timber_dark, Vector3(ramp_pitch, 0.0, 0.0))
	# Stringers keep the deck visually continuous onto the beach abutment & over missing boards.
	for sx in [-1.6, 0.0, 1.6]:
		_box(wharf, Vector3(0.22, 0.22, 46.0), Vector3(float(sx), DECK_Y - 0.24, 30.8), _timber_dark)
	# T-head landing stage.
	for pi in 8:
		_box(wharf, Vector3(13.0, 0.12, 0.9), Vector3(0.0, DECK_Y - 0.06, 6.0 + float(pi) * 1.0), _timber if pi % 2 else _timber_dark)
	for corner in [Vector3(-6.2, 0, 5.8), Vector3(6.2, 0, 5.8), Vector3(-6.2, 0, 13.2), Vector3(6.2, 0, 13.2)]:
		_cyl(wharf, 0.26, 0.3, 4.6, corner + Vector3(0, DECK_Y - 0.1, 0), _timber_dark, 7)
		_cyl(wharf, 0.3, 0.3, 0.3, corner + Vector3(0, DECK_Y + 2.15, 0), _rope, 10)
	# Dead harbour lanterns along the wharf (P5 relights them on Tier 1+).
	_wharf_lanterns.clear()
	for z in [46.0, 34.0, 22.0, 12.0]:
		_cyl(wharf, 0.07, 0.09, 2.6, Vector3(1.95, DECK_Y + 1.3, z), _rust, 6)
		_wharf_lanterns.append(_box(wharf, Vector3(0.32, 0.42, 0.32), Vector3(1.95, DECK_Y + 2.75, z), _glass_dead))
		_box(wharf, Vector3(0.42, 0.06, 0.42), Vector3(1.95, DECK_Y + 3.0, z), _rust)
	# Mooring cleats and a frayed line trailing into the water.
	for z in [10.5, 7.5]:
		_box(wharf, Vector3(0.5, 0.16, 0.18), Vector3(6.0, DECK_Y + 0.08, z), _rust)
	_cyl(wharf, 0.05, 0.05, 6.5, Vector3(8.6, DECK_Y - 0.4, 9.0), _rope, 6, Vector3(0, 0, PI * 0.5 - 0.18))
	# Aircraft & boat solids: pilings and deck stop hulls, swimmers, and wingtips (wharf runs z = 6..54).
	_solid(Vector3(4.6, 3.0, 48.0), Vector3(0.0, -0.2, 30.0))
	_solid(Vector3(13.6, 3.0, 8.6), Vector3(0.0, -0.2, 9.6))
	# Leaning derelict lattice crane at the T-head.
	var crane := Node3D.new()
	crane.position = Vector3(-4.6, DECK_Y, 8.0)
	crane.rotation = Vector3(0.0, 0.6, 0.07)
	wharf.add_child(crane)
	for c in [Vector3(-0.6, 0, -0.6), Vector3(0.6, 0, -0.6), Vector3(-0.6, 0, 0.6), Vector3(0.6, 0, 0.6)]:
		_box(crane, Vector3(0.14, 7.5, 0.14), c + Vector3(0, 3.75, 0), _rust)
	for y in [1.5, 3.0, 4.5, 6.0]:
		_box(crane, Vector3(1.3, 0.1, 0.1), Vector3(0, y, -0.6), _rust, Vector3(0, 0, 0.6))
		_box(crane, Vector3(1.3, 0.1, 0.1), Vector3(0, y, 0.6), _rust, Vector3(0, 0, -0.6))
	_box(crane, Vector3(0.24, 0.24, 9.0), Vector3(0, 7.6, -3.6), _rust, Vector3(0.22, 0, 0))
	_cyl(crane, 0.025, 0.025, 4.2, Vector3(0, 6.6, -7.6), _rope, 5)
	_box(crane, Vector3(0.5, 0.35, 0.5), Vector3(0, 4.4, -7.6), _rust)

func _build_loading_edge() -> void:
	## Sprint 01 · Painted First Light Wharf Loading Edges beside Skiff (west flank) & Seaplane (east T-head).
	## Hidden at Tier 0 (Derelict Cove) so Minute-1 players aren't lured into packing starter driftwood into the Skiff hold!
	var le := Node3D.new()
	le.name = "FirstLightLoadingEdges"
	le.visible = false
	_loading_edge_group = le
	add_child(le)
	var vermilion := _std(Color("#c44a32"), 0.72)
	var cream := _std(Color("#e8dec5"), 0.84)
	var brass := _std(Palette.BRASS_BRIGHT, 0.32, 0.72)
	# West Skiff Loading Edge stripe (x=-2.05, z=14.2..21.2)
	_box(le, Vector3(0.32, 0.04, 7.0), Vector3(-2.02, DECK_Y + 0.02, 17.6), vermilion)
	_box(le, Vector3(0.12, 0.05, 6.6), Vector3(-1.72, DECK_Y + 0.02, 17.6), cream)
	# Staging pallet, brass parcel ledger post, and stencilled sample crate on west loading edge
	_box(le, Vector3(1.1, 0.10, 1.8), Vector3(-1.45, DECK_Y + 0.05, 19.8), _timber_dark)
	_cyl(le, 0.08, 0.10, 1.45, Vector3(-1.82, DECK_Y + 0.72, 15.2), _timber_dark, 6)
	_box(le, Vector3(0.46, 0.32, 0.08), Vector3(-1.82, DECK_Y + 1.42, 15.2), brass, Vector3(-0.35, PI * 0.5, 0.0))
	var sample_crate := KitVisuals.build_hero_prop("sealed_parcel_crate")
	if sample_crate != null:
		sample_crate.position = Vector3(-1.42, DECK_Y + 0.10, 19.9)
		sample_crate.scale = Vector3.ONE * 0.78
		le.add_child(sample_crate)
	var lbl_w := Label3D.new()
	lbl_w.text = "LOADING EDGE [L]\nSKIFF PARCELS"
	lbl_w.font_size = 34
	lbl_w.pixel_size = 0.0072
	lbl_w.modulate = Color("#f6e0aa")
	lbl_w.position = Vector3(-1.85, DECK_Y + 2.15, 15.2)
	lbl_w.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	le.add_child(lbl_w)
	# East T-Head Seaplane Loading Edge stripe (x=+6.32, z=6.6..12.6)
	_box(le, Vector3(0.32, 0.04, 6.0), Vector3(6.28, DECK_Y + 0.02, 9.6), vermilion)
	_box(le, Vector3(0.12, 0.05, 5.6), Vector3(5.98, DECK_Y + 0.02, 9.6), cream)
	var lbl_e := Label3D.new()
	lbl_e.text = "AIRCRAFT CARGO [L]"
	lbl_e.font_size = 32
	lbl_e.pixel_size = 0.0070
	lbl_e.modulate = Color("#f6e0aa")
	lbl_e.position = Vector3(6.10, DECK_Y + 1.95, 12.2)
	lbl_e.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	le.add_child(lbl_e)

func _build_apron_and_switchback() -> void:
	## Sprint 02 · Working harbour apron, leeward fish steps & net sheds, walkable inhabited
	## switchback up to the Bluff Terrace with rainwater pipes, and marked Public Tide-Catch Rack.
	var ap := Node3D.new()
	ap.name = "FirstLightApronAndSwitchback"
	add_child(ap)
	var stone := _std(Color("#6a645a"), 0.90)
	var copper := _std(Color("#b65e32"), 0.44, 0.50)
	var net_col := _std(Color("#5c685e"), 0.92)
	var brass := _std(Palette.BRASS_BRIGHT, 0.34, 0.70)

	# 1. Walkable beach apron seawall coping & leeward stone fish steps descending cleanly to the waterline!
	for sx in [-12.0, 11.5]:
		# Solid stone landing pad flush on dry berm (no coplanar sand Z-fighting!)
		_box(ap, Vector3(6.4, 0.28, 2.2), Vector3(sx, BEACH_Y + 0.02, 58.6), stone)
		for st in 5:
			var t_st := float(st) / 4.0
			var sz_st := lerpf(57.4, 52.8, t_st)
			var sy_st := maxf(lerpf(BEACH_Y - 0.06, 0.08, t_st), beach_height_at(sx, sz_st) + 0.06)
			_box(ap, Vector3(4.4, 0.34, 1.25), Vector3(sx, sy_st - 0.14, sz_st), stone)
	# Leeward net drying racks on west shore frontage (-20, BEACH_Y, 61.5 — squarely on dry sand!)
	for ri in 2:
		var rx := -17.5 - float(ri) * 3.8
		var ry := beach_height_at(rx, 61.5)
		_cyl(ap, 0.08, 0.10, 2.5, Vector3(rx - 1.2, ry + 1.2, 61.5), _timber_dark, 6)
		_cyl(ap, 0.08, 0.10, 2.5, Vector3(rx + 1.2, ry + 1.2, 61.5), _timber_dark, 6)
		_cyl(ap, 0.06, 0.06, 2.7, Vector3(rx, ry + 2.35, 61.5), _timber, 6, Vector3(0, 0, PI * 0.5))
		_box(ap, Vector3(2.2, 1.55, 0.08), Vector3(rx, ry + 1.45, 61.5), net_col, Vector3(0.08, 0.0, 0.0))

	# 2. Public Tide-Catch Rack on east-lee shore frontage (22.0, BEACH_Y, 59.5)
	tide_rack_node = Node3D.new()
	tide_rack_node.name = "PublicTideCatchRack"
	tide_rack_node.position = TIDE_RACK_LOCAL
	ap.add_child(tide_rack_node)
	var rack_glb := KitVisuals.build_hero_prop("tide_catch_rack")
	if rack_glb != null:
		tide_rack_node.add_child(rack_glb)
	else:
		_box(tide_rack_node, Vector3(3.4, 0.35, 2.2), Vector3(0, 0.18, 0), _timber_dark)
	tide_rack_bundles.clear()
	for bi in TIDE_RACK_CAP:
		var bn := Node3D.new()
		bn.name = "TideCatchBundle_%d" % bi
		var bx := -1.05 + float(bi % 3) * 1.05
		var bz := -0.32 + float(bi / 3) * 0.68
		bn.position = Vector3(bx, 0.46, bz)
		tide_rack_node.add_child(bn)
		if bi % 2 == 0:
			_cyl(bn, 0.14, 0.16, 1.15, Vector3(0, 0.12, 0), _timber, 7, Vector3(PI * 0.5, 0.2, 0))
			_cyl(bn, 0.12, 0.13, 1.05, Vector3(0.18, 0.24, 0), _timber_dark, 7, Vector3(PI * 0.5, -0.15, 0))
		else:
			_box(bn, Vector3(0.68, 0.44, 0.56), Vector3(0, 0.22, 0), _rust)
			_box(bn, Vector3(0.72, 0.08, 0.60), Vector3(0, 0.42, 0), brass)
		tide_rack_bundles.append(bn)
	tide_rack_label = Label3D.new()
	tide_rack_label.text = "PUBLIC TIDE CATCH [F]\n3/6 WASHED LOTS"
	tide_rack_label.font_size = 34
	tide_rack_label.pixel_size = 0.0076
	tide_rack_label.modulate = Color("#c8f4df")
	tide_rack_label.position = Vector3(0.0, 2.55, 0.0)
	tide_rack_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tide_rack_node.add_child(tide_rack_label)

	# 3. Walkable Inhabited Switchback Ramps, Landings, Rainwater Pipes & Terrace Cottage Shell
	for s in [[32.6, 4.4, 81.4, 4.4, 4.0], [26.1, 7.5, 87.1, 4.6, 4.2]]:
		var lx := float(s[0])
		var ly := float(s[1])
		var lz := float(s[2])
		var lw := float(s[3])
		var ld := float(s[4])
		_box(ap, Vector3(lw, 0.28, ld), Vector3(lx, ly - 0.14, lz), _timber)
		_box(ap, Vector3(lw - 0.4, ly, ld - 0.4), Vector3(lx, ly * 0.5 - 0.14, lz), stone)
	for r in SWITCHBACK_RAMPS:
		var a: Vector3 = r["a"]
		var b: Vector3 = r["b"]
		var mid := (a + b) * 0.5
		var delta := b - a
		var flat_len := Vector2(delta.x, delta.z).length()
		var slope_len := delta.length()
		var yaw_r := atan2(delta.x, delta.z)
		var pitch_r := -atan2(delta.y, maxf(flat_len, 0.1))
		var ramp_root := Node3D.new()
		ramp_root.position = mid
		ramp_root.rotation = Vector3(0.0, yaw_r, 0.0)
		ap.add_child(ramp_root)
		_box(ramp_root, Vector3(2.9, 0.24, slope_len + 0.5), Vector3(0, -0.12, 0), _timber, Vector3(pitch_r, 0, 0))
		# Retaining timber handrails & copper rainwater runnel pipe alongside the switchback!
		for side in [-1.36, 1.36]:
			_box(ramp_root, Vector3(0.12, 0.12, slope_len + 0.3), Vector3(side, 0.92, 0), _timber_dark, Vector3(pitch_r, 0, 0))
		_cyl(ramp_root, 0.06, 0.06, slope_len + 0.4, Vector3(1.52, 0.28, 0), copper, 8, Vector3(PI * 0.5 + pitch_r, 0, 0))
		# Support bents beneath ramp
		for t_b in [-0.32, 0.0, 0.32]:
			var bp: Vector3 = a.lerp(b, 0.5 + float(t_b))
			var ph := maxf(1.2, bp.y - BEACH_Y + 0.6)
			_cyl(ap, 0.14, 0.18, ph, Vector3(bp.x, bp.y - ph * 0.5 - 0.1, bp.z), _timber_dark, 6)
	# Terrace shelter cottage shell & rainwater cistern at the top of the switchback!
	var cot_root := Node3D.new()
	cot_root.name = "SwitchbackTerraceCottage"
	cot_root.position = Vector3(12.5, LOOKOUT_Y, 94.6)
	ap.add_child(cot_root)
	var cot_glb := KitVisuals.build_hero_prop("switchback_cottage_shell")
	if cot_glb != null:
		cot_root.add_child(cot_glb)
	else:
		_box(cot_root, Vector3(4.6, 2.8, 3.4), Vector3(0, 1.4, 0), _timber)
	_cottage_awning_node = Node3D.new()
	_cottage_awning_node.name = "SettledCottageAwning"
	_cottage_awning_node.position = Vector3(1.05, 1.92, -1.36)
	_cottage_awning_node.visible = false
	var cot_awn := KitVisuals.build_hero_prop("commuter_awning_window")
	if cot_awn != null:
		_cottage_awning_node.add_child(cot_awn)
	cot_root.add_child(_cottage_awning_node)

	# 4. Sprint 03 · Wharf Weather Forecast Flagstaff (reads from shared SkyClock!)
	var wf_root := Node3D.new()
	wf_root.name = "WharfWeatherFlagstaff"
	wf_root.position = Vector3(-2.05, DECK_Y, 13.0)
	ap.add_child(wf_root)
	_cyl(wf_root, 0.06, 0.09, 6.2, Vector3(0.0, 3.1, 0.0), _timber_dark, 7)
	_cyl(wf_root, 0.04, 0.04, 1.8, Vector3(0.0, 5.1, 0.0), _timber, 6, Vector3(0.0, 0.0, PI * 0.5))
	_weather_flag_piv = Node3D.new()
	_weather_flag_piv.name = "WeatherPennantPivot"
	_weather_flag_piv.position = Vector3(0.0, 5.65, 0.0)
	wf_root.add_child(_weather_flag_piv)
	_weather_flag_hi = _box(_weather_flag_piv, Vector3(1.65, 0.48, 0.05), Vector3(0.88, 0.0, 0.0), _std(Color("#4ca696"), 0.85))
	_weather_flag_lo = _box(_weather_flag_piv, Vector3(1.35, 0.42, 0.05), Vector3(0.74, -0.62, 0.0), _std(Color("#e8a84a"), 0.85))
	_weather_flag_lo.visible = false
	_weather_flag_lbl = Label3D.new()
	_weather_flag_lbl.text = "FAIR SKIES"
	_weather_flag_lbl.font_size = 30
	_weather_flag_lbl.pixel_size = 0.0068
	_weather_flag_lbl.modulate = Color("#c8f4df")
	_weather_flag_lbl.position = Vector3(0.0, 6.55, 0.0)
	_weather_flag_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	wf_root.add_child(_weather_flag_lbl)

	# 5. Sprint 03 · Maren's Dry Passenger Stop (revealed permanently when 'The dry hook' is commissioned!)
	_dry_shelter_node = Node3D.new()
	_dry_shelter_node.name = "MarenDryPassengerStop"
	_dry_shelter_node.position = Vector3(3.15, DECK_Y, 40.5)
	_dry_shelter_node.visible = false
	ap.add_child(_dry_shelter_node)
	var sh_glb := KitVisuals.build_hero_prop("dry_passenger_shelter")
	if sh_glb != null:
		_dry_shelter_node.add_child(sh_glb)
	else:
		_box(_dry_shelter_node, Vector3(2.2, 2.6, 3.6), Vector3(0, 1.3, 0), _timber)
	var sh_lbl := Label3D.new()
	sh_lbl.text = "MAREN'S DRY PASSENGER STOP"
	sh_lbl.font_size = 30
	sh_lbl.pixel_size = 0.0066
	sh_lbl.modulate = Color("#ffdca0")
	sh_lbl.position = Vector3(0.0, 3.35, 0.0)
	sh_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_dry_shelter_node.add_child(sh_lbl)

	# 6. Sprint 03 · Container for Settled Commuter Lit Awnings mounted on Bunkhouses!
	_settled_awnings_root = Node3D.new()
	_settled_awnings_root.name = "SettledHouseholdAwnings"
	ap.add_child(_settled_awnings_root)

func _set_flag_color(mi: MeshInstance3D, col: Color) -> void:
	if mi == null or not is_instance_valid(mi):
		return
	var m: Material = mi.material_override
	if m is ShaderMaterial:
		(m as ShaderMaterial).set_shader_parameter("albedo_color", col)
	elif m is StandardMaterial3D:
		(m as StandardMaterial3D).albedo_color = col

func sync_weather_flags(forecast: Dictionary, clock: float) -> void:
	if _weather_flag_hi == null:
		return
	var st := str(forecast.get("flag_state", "fair"))
	var flutter := sin(clock * (6.2 if st == "rain" else (3.8 if st == "warning" else 1.9))) * (0.20 if st == "rain" else 0.09)
	if _weather_flag_piv != null:
		_weather_flag_piv.rotation.y = flutter
	if st == "rain":
		_set_flag_color(_weather_flag_hi, Color("#d94436"))
		_weather_flag_lo.visible = true
		_set_flag_color(_weather_flag_lo, Color("#f0a23a"))
		_weather_flag_lbl.text = "RAIN SQUALL · COVER HOOKS"
		_weather_flag_lbl.modulate = Color("#ff9880")
	elif st == "warning":
		_set_flag_color(_weather_flag_hi, Color("#f0a23a"))
		_weather_flag_lo.visible = true
		_set_flag_color(_weather_flag_lo, Color("#e8dec5"))
		_weather_flag_lbl.text = "RAIN IN ~%ds" % ceili(float(forecast.get("seconds_until_rain", 60.0)))
		_weather_flag_lbl.modulate = Color("#ffe09c")
	else:
		_set_flag_color(_weather_flag_hi, Color("#4ca696"))
		_weather_flag_lo.visible = false
		_weather_flag_lbl.text = "FAIR SKIES"
		_weather_flag_lbl.modulate = Color("#c8f4df")

func sync_society_visuals(save, bay_builder, npr_pipeline = null) -> void:
	if save == null:
		return
	var dry_done := str((save.chapters.get("dry_hook", {}) as Dictionary).get("state", "unseen")) == "complete"
	if _dry_shelter_node != null:
		_dry_shelter_node.visible = dry_done
	var hh_count := (save.settled_households as Array).size()
	if _cottage_awning_node != null:
		_cottage_awning_node.visible = hh_count >= 1
	if _settled_awnings_root == null:
		return
	for c in _settled_awnings_root.get_children():
		c.queue_free()
	if hh_count <= 0 or bay_builder == null:
		return
	var bunks: Array = bay_builder.pieces_with_tag("bunkhouse")
	for hi in hh_count:
		if bunks.is_empty():
			break
		var brec: Dictionary = bunks[hi % bunks.size()]
		var bpos: Vector3 = (brec["pos"] as Vector3) - CENTER
		var byaw: float = float(brec.get("yaw", 0.0))
		var side_off := Vector3(1.15 if hi % 2 == 0 else -1.15, 2.05, -2.08).rotated(Vector3.UP, -byaw)
		var wn := Node3D.new()
		wn.name = "SettledAwning_%d" % hi
		wn.position = bpos + side_off
		wn.rotation.y = -byaw
		var glb := KitVisuals.build_hero_prop("commuter_awning_window")
		if glb != null:
			wn.add_child(glb)
		else:
			_box(wn, Vector3(1.4, 1.0, 0.25), Vector3.ZERO, _glass_lit)
		_settled_awnings_root.add_child(wn)
	if npr_pipeline != null:
		npr_pipeline.convert_subtree(_settled_awnings_root)
		if dry_done and _dry_shelter_node != null:
			npr_pipeline.convert_subtree(_dry_shelter_node)

func sync_tide_rack_visuals(stock: Array) -> void:
	for i in tide_rack_bundles.size():
		tide_rack_bundles[i].visible = (i < stock.size())
	if tide_rack_label != null:
		var dw := 0
		var sc := 0
		for it in stock:
			if str(it) == "driftwood":
				dw += 1
			elif str(it) == "scrap":
				sc += 1
		if stock.is_empty():
			tide_rack_label.text = "PUBLIC TIDE CATCH [F]\nEMPTY · NEXT TIDE"
			tide_rack_label.modulate = Color("#ffd0a0")
		else:
			tide_rack_label.text = "PUBLIC TIDE CATCH [F]\n%d Wood · %d Scrap (%d/%d)" % [dw, sc, stock.size(), TIDE_RACK_CAP]
			tide_rack_label.modulate = Color("#c8f4df")

func _build_ruins() -> void:
	# Collapsed beach shack: three standing walls, a fallen gable and a sagging roof.
	var shack := Node3D.new()
	shack.name = "CollapsedShack"
	shack.position = Vector3(-24.0, BEACH_Y, 72.0)
	shack.rotation.y = 0.22
	add_child(shack)
	_box(shack, Vector3(7.2, 0.3, 6.0), Vector3(0, 0.15, 0), _timber_dark)
	_box(shack, Vector3(7.0, 3.0, 0.22), Vector3(0, 1.65, 2.9), _timber)
	_box(shack, Vector3(0.22, 3.0, 5.6), Vector3(-3.45, 1.65, 0.1), _timber)
	_box(shack, Vector3(0.22, 1.7, 5.6), Vector3(3.45, 1.0, 0.1), _timber, Vector3(0, 0, -0.18))
	_box(shack, Vector3(7.6, 0.18, 4.2), Vector3(-0.4, 2.7, 1.2), _timber_dark, Vector3(-0.42, 0, 0.12))
	_box(shack, Vector3(4.2, 0.18, 3.6), Vector3(1.6, 0.9, -2.0), _timber_dark, Vector3(0.9, 0.3, 0.2))
	_box(shack, Vector3(1.1, 1.0, 0.1), Vector3(-1.4, 1.9, 3.02), _glass_dead)
	var shack_sh := BoxShape3D.new()
	shack_sh.size = Vector3(7.0, 3.0, 5.8)
	Contact.solid(shack, shack_sh, Vector3(0, 1.4, 0))
	# Rusted fuel shed with a punctured tank (the first thing a trader seaplane will need: P5).
	var shed := Node3D.new()
	shed.name = "RustedFuelShed"
	shed.position = Vector3(24.0, BEACH_Y, 66.0)
	shed.rotation.y = -0.35
	add_child(shed)
	_cyl(shed, 1.5, 1.5, 4.8, Vector3(0, 1.6, 0), _rust, 14, Vector3(0, 0, PI * 0.5))
	for x in [-1.6, 1.6]:
		_box(shed, Vector3(0.3, 0.9, 2.6), Vector3(x, 0.45, 0), _timber_dark)
	_box(shed, Vector3(0.6, 0.5, 0.06), Vector3(0.8, 2.2, 1.46), _std(Color("#1c1a18"), 0.9))
	_cyl(shed, 0.08, 0.08, 6.0, Vector3(-2.2, 0.35, 3.8), _rust, 6, Vector3(PI * 0.5, 0.5, 0))
	_solid(Vector3(5.2, 3.0, 3.4), shed.position + Vector3(0, 1.5, 0))
	# Beached, half-swamped wooden coastal sailboat canted cleanly on the east foreshore sand (never floating offshore!)
	var bsk_x := 36.5
	var bsk_z := 61.5
	var bsk_y := beach_height_at(bsk_x, bsk_z) + 0.12
	var skiff := Node3D.new()
	skiff.name = "BeachedSkiff"
	skiff.position = Vector3(bsk_x, bsk_y, bsk_z)
	skiff.rotation = Vector3(0.10, -0.85, 0.32)
	add_child(skiff)
	_solid(Vector3(3.2, 1.6, 5.2), Vector3(bsk_x, bsk_y + 0.65, bsk_z))
	var bskiff_glb := KitVisuals.build_hero_prop("fishing_skiff")
	if bskiff_glb != null:
		bskiff_glb.name = "BeachedSkiffGLB"
		bskiff_glb.scale = Vector3.ONE * 0.88
		skiff.add_child(bskiff_glb)
	else:
		var hull := SphereMesh.new()
		hull.radius = 1.0
		hull.height = 2.0
		var hmi := MeshInstance3D.new()
		hmi.mesh = hull
		hmi.material_override = _timber
		hmi.scale = Vector3(1.1, 0.55, 3.0)
		skiff.add_child(hmi)
		_box(skiff, Vector3(1.9, 0.08, 0.3), Vector3(0, 0.4, 0.6), _timber_dark)
		_box(skiff, Vector3(0.8, 0.5, 0.06), Vector3(0.7, 0.1, -1.4), _std(Color("#1a1612"), 0.9), Vector3(0, 0.4, 0))
	# Washed-up crates and a half-buried anchor (inland clear of east apron seawall coping).
	for i in 5:
		var c := _box(self, Vector3(0.9, 0.7, 0.8), Vector3(5.2 + float(i) * 2.1, BEACH_Y + 0.3 + float(i % 2) * 0.1, 61.5 + sin(float(i)) * 1.4), _timber_dark)
		c.rotation = Vector3(0.1 * float(i % 3), float(i) * 0.7, 0.18 * float(i % 2))
	_box(self, Vector3(0.2, 2.2, 0.2), Vector3(-40.0, BEACH_Y + 0.6, 58.0), _rust, Vector3(0.5, 0.2, 0.3))
	_box(self, Vector3(1.8, 0.2, 0.2), Vector3(-40.3, BEACH_Y - 0.1, 58.5), _rust, Vector3(0.5, 0.2, 0.3))

func _build_salvage_piles() -> void:
	# Visible salvage waiting for hands-on collection (P2-P4: driftwood, scrap, rope, planks).
	salvage_nodes.clear()
	var crags := Archipelago.shared_crag_meshes()
	var specs := [
		{"id": "bay_dw_beach", "kind": "driftwood", "label": "Washed Driftwood", "pos": Vector3(-4.0, BEACH_Y, 59.0), "yield": {"driftwood": 6}},
		{"id": "bay_dw_west", "kind": "driftwood", "label": "Driftwood Timber Stack", "pos": Vector3(-28.0, BEACH_Y, 64.0), "yield": {"driftwood": 6, "rope": 2}},
		{"id": "bay_dw_south", "kind": "driftwood", "label": "Driftwood Beam Pile", "pos": Vector3(-10.0, BEACH_Y, 82.0), "yield": {"driftwood": 6}},
		{"id": "bay_dw_east", "kind": "driftwood", "label": "East Cove Driftwood", "pos": Vector3(36.0, BEACH_Y, 72.0), "yield": {"driftwood": 5, "rope": 2}},
		{"id": "bay_sc_east", "kind": "scrap", "label": "Rusted Boiler Scrap", "pos": Vector3(14.0, BEACH_Y, 74.0), "yield": {"scrap": 4}},
		{"id": "bay_sc_west", "kind": "scrap", "label": "Salvaged Iron Plate", "pos": Vector3(-26.0, BEACH_Y, 78.0), "yield": {"scrap": 4, "brass": 1}},
	]
	for i in specs.size():
		var spec: Dictionary = specs[i]
		var pile := Node3D.new()
		pile.name = "Salvage_%s_%d" % [spec["kind"], i]
		pile.position = spec["pos"]
		pile.set_meta("salvage_kind", spec["kind"])
		add_child(pile)
		salvage_piles.append(pile)
		salvage_nodes.append({
			"id": str(spec["id"]),
			"kind": str(spec["kind"]),
			"label": str(spec["label"]),
			"world_pos": CENTER + (spec["pos"] as Vector3),
			"yield": (spec["yield"] as Dictionary).duplicate(),
			"charges": SALVAGE_CHARGES,
			"max_charges": SALVAGE_CHARGES,
			"cooldown": 0.0,
			"node": pile,
		})
		if str(spec["kind"]) == "driftwood":
			for j in 6:
				var a := float(j) * 1.1 + float(i)
				_cyl(pile, 0.16 + 0.04 * float(j % 3), 0.2, 2.6 + float(j % 4) * 0.7, Vector3(cos(a) * 0.6, 0.25 + float(j / 3) * 0.32, sin(a) * 0.5), _std(Color("#9a8a74").lerp(Color("#c9bba2"), float(j) / 6.0), 0.95), 6, Vector3(PI * 0.5, a, 0.1))
		else:
			var heap := MeshInstance3D.new()
			heap.mesh = crags[i % crags.size()]
			heap.material_override = _rust
			heap.scale = Vector3(1.6, 0.8, 1.3)
			heap.position = Vector3(0, 0.35, 0)
			pile.add_child(heap)
			for j in 4:
				_box(pile, Vector3(1.2, 0.06, 0.7), Vector3(sin(float(j) * 2.0) * 0.9, 0.5 + float(j) * 0.12, cos(float(j) * 1.4) * 0.8), _rust, Vector3(0.4 * float(j), float(j), 0.2))

func sync_salvage_pile(pile: Dictionary) -> void:
	var node: Node3D = pile["node"]
	var remaining := int(pile["charges"])
	node.scale = Vector3.ONE * (0.35 + 0.65 * float(remaining) / float(pile["max_charges"]))
	node.visible = remaining > 0

func _build_drowned_pilings() -> void:
	# Rows of drowned pilings in the western ruins shallows (strictly clear of Old Wharf and Skiff mooring channel x in [-13, 0]).
	for i in 15:
		var row := i / 5
		var x := -42.0 + float(i % 5) * 6.5 + float(row) * 1.4
		var z := 40.0 - float(row) * 9.5
		var h := 1.4 + float((i * 7) % 5) * 0.45
		var p_pos := Vector3(x, h * 0.5 - 0.4, z)
		_cyl(self, 0.24, 0.3, h, p_pos, _timber_dark, 7, Vector3(0.08 * sin(float(i)), 0, 0.1 * cos(float(i) * 1.3)))
		var psh := CylinderShape3D.new()
		psh.radius = 0.32
		psh.height = h + 1.2
		Contact.solid(self, psh, Vector3(x, h * 0.5 - 0.6, z))

func _build_sign() -> void:
	var post := Node3D.new()
	post.position = Vector3(-3.8, beach_height_at(-3.8, 58.2), 58.2)
	post.rotation.y = PI
	add_child(post)
	_cyl(post, 0.1, 0.12, 3.2, Vector3(0, 1.6, 0), _timber_dark, 6)
	_box(post, Vector3(3.6, 0.9, 0.12), Vector3(0, 2.8, 0), _timber, Vector3(0, 0, -0.06))
	var label := Label3D.new()
	label.text = "FIRST LIGHT BAY"
	label.font_size = 64
	label.pixel_size = 0.0075
	label.outline_size = 6
	label.modulate = Palette.SAIL
	label.outline_modulate = Color(Palette.INK, 0.9)
	label.position = Vector3(0, 2.82, 0.08)
	label.rotation.z = -0.06
	post.add_child(label)

func _build_bay_flora_and_dressing() -> void:
	# 1) Stylized Mediterranean Ghibli umbrella pines perched along First Light Bay's cove cliffs & ridges (1 MultiMesh).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.22; trunk.bottom_radius = 0.36; trunk.height = 4.6; trunk.radial_segments = 7
	var t_arr := trunk.get_mesh_arrays()
	var t_v: PackedVector3Array = t_arr[Mesh.ARRAY_VERTEX]
	var t_n: PackedVector3Array = t_arr[Mesh.ARRAY_NORMAL]
	var t_i: PackedInt32Array = t_arr[Mesh.ARRAY_INDEX]
	for idx in t_i:
		st.set_color(Color("#5d412c"))
		st.set_normal(t_n[idx])
		# Extend root base -1.6 m below origin so trees seated on cliff edges never float!
		st.add_vertex(t_v[idx] + Vector3(0.0, 0.7, 0.0))
	var canopy_tiers := [
		[Vector3(-0.6, 2.3, 0.35), Vector3(1.6, 0.85, 1.5), Color("#335c38")],
		[Vector3(0.55, 2.5, -0.35), Vector3(1.5, 0.82, 1.45), Color("#3c6b3f")],
		[Vector3(0.0, 3.2, 0.0), Vector3(2.35, 1.02, 2.25), Color("#477c45")],
		[Vector3(-0.7, 3.7, 0.4), Vector3(1.85, 0.88, 1.75), Color("#588f4c")],
		[Vector3(0.65, 3.8, -0.3), Vector3(1.75, 0.84, 1.65), Color("#67a052")],
		[Vector3(0.0, 4.3, 0.0), Vector3(1.35, 0.68, 1.35), Color("#78b05c")],
	]
	for tier in canopy_tiers:
		var sp := SphereMesh.new()
		sp.radius = 1.0; sp.height = 1.7; sp.radial_segments = 8; sp.rings = 4
		var s_arr := sp.get_mesh_arrays()
		var s_v: PackedVector3Array = s_arr[Mesh.ARRAY_VERTEX]
		var s_n: PackedVector3Array = s_arr[Mesh.ARRAY_NORMAL]
		var s_i: PackedInt32Array = s_arr[Mesh.ARRAY_INDEX]
		var off: Vector3 = tier[0] as Vector3
		var sc: Vector3 = tier[1] as Vector3
		var col: Color = tier[2] as Color
		for idx in s_i:
			var v := Vector3(s_v[idx].x * sc.x, s_v[idx].y * sc.y, s_v[idx].z * sc.z) + off
			var g := clampf(0.76 + (s_v[idx].y + 0.8) * 0.22, 0.62, 1.16)
			st.set_color(Color(col.r * g, col.g * g, col.b * g, 1.0))
			st.set_normal(s_n[idx])
			st.add_vertex(v)
	var pine_mesh := st.commit()

	var tree_spots := [
		# Grounded cleanly on beach rear fringe (y = BEACH_Y - 0.1), Lookout/Overlook plateaus (y = 10.6 / 24.0), and Headland/Back-Cliff rims!
		Vector3(-42.0, beach_height_at(-42.0, 81.0) - 0.1, 81.0), Vector3(-35.0, beach_height_at(-35.0, 84.0) - 0.1, 84.0), Vector3(-28.0, beach_height_at(-28.0, 86.5) - 0.1, 86.5),
		Vector3(-18.0, beach_height_at(-18.0, 87.5) - 0.1, 87.5), Vector3(-6.0, beach_height_at(-6.0, 88.0) - 0.1, 88.0), Vector3(3.0, beach_height_at(3.0, 87.5) - 0.1, 87.5),
		Vector3(37.5, beach_height_at(37.5, 86.0) - 0.1, 86.0), Vector3(39.5, beach_height_at(39.5, 80.5) - 0.1, 80.5), Vector3(44.0, beach_height_at(44.0, 77.0) - 0.1, 77.0),
		Vector3(16.2, LOOKOUT_Y - 0.1, 96.5), Vector3(7.5, LOOKOUT_Y - 0.1, 96.5),
		Vector3(-56.0, 23.8, 86.0), Vector3(-68.0, 23.8, 81.0), Vector3(-60.0, 23.8, 76.0),
		Vector3(58.0, 23.8, 78.0), Vector3(70.0, 23.8, 77.0), Vector3(63.0, 23.8, 70.0),
		Vector3(-106.0, 69.5, 10.0), Vector3(-118.0, 69.8, 32.0), Vector3(-128.0, 69.8, -14.0),
		Vector3(-142.0, 69.8, 18.0), Vector3(-114.0, 69.5, -24.0),
		Vector3(108.0, 83.5, 14.0), Vector3(122.0, 83.8, -16.0), Vector3(134.0, 83.8, 28.0),
		Vector3(148.0, 83.8, 4.0), Vector3(118.0, 83.5, 42.0),
		Vector3(-76.0, 106.5, 148.0), Vector3(-42.0, 106.8, 152.0), Vector3(-8.0, 106.8, 154.0),
		Vector3(26.0, 106.8, 152.0), Vector3(60.0, 106.8, 148.0), Vector3(92.0, 106.5, 142.0),
		Vector3(-68.0, 25.8, 18.0),
	]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = pine_mesh
	mm.instance_count = tree_spots.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 251227
	for i in tree_spots.size():
		var p: Vector3 = tree_spots[i]
		var sc := rng.randf_range(0.92, 1.75)
		var tilt := Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(0.0, TAU), rng.randf_range(-0.08, 0.08))
		var b := Basis.from_euler(tilt).scaled(Vector3(sc * rng.randf_range(0.9, 1.25), sc, sc * rng.randf_range(0.9, 1.25)))
		mm.set_instance_transform(i, Transform3D(b, p))
		var tint := rng.randf_range(0.84, 1.14)
		mm.set_instance_color(i, Color(tint * 0.96, tint, tint * 0.92, 1.0))

	var tmat := StandardMaterial3D.new()
	tmat.vertex_color_use_as_albedo = true
	tmat.roughness = 0.88
	var pines := MultiMeshInstance3D.new()
	pines.name = "BayCoastalPines"
	pines.multimesh = mm
	pines.material_override = tmat
	pines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(pines)

	# 2) Weathered waterfront boulders & cargo barrels dotting the upper cove sand fringe (1 MultiMesh).
	var b_st := SurfaceTool.new()
	b_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b_cyl := CylinderMesh.new()
	b_cyl.top_radius = 0.34; b_cyl.bottom_radius = 0.36; b_cyl.height = 0.88; b_cyl.radial_segments = 10
	var b_arr := b_cyl.get_mesh_arrays()
	var bv: PackedVector3Array = b_arr[Mesh.ARRAY_VERTEX]
	var bn: PackedVector3Array = b_arr[Mesh.ARRAY_NORMAL]
	var bi: PackedInt32Array = b_arr[Mesh.ARRAY_INDEX]
	for idx in bi:
		b_st.set_color(Color("#8c5636"))
		b_st.set_normal(bn[idx])
		b_st.add_vertex(bv[idx] + Vector3(0.0, 0.44, 0.0))
	var barrel_mesh := b_st.commit()

	var prop_spots := [
		Vector3(-34.0, BEACH_Y, 66.0), Vector3(-33.1, BEACH_Y, 66.8), Vector3(-16.5, BEACH_Y, 69.5),
		Vector3(-15.7, BEACH_Y, 70.1), Vector3(-4.8, BEACH_Y, 56.8), Vector3(5.6, BEACH_Y, 56.4),
		Vector3(16.2, BEACH_Y, 67.2), Vector3(17.1, BEACH_Y, 67.8), Vector3(29.0, BEACH_Y, 69.0),
		Vector3(30.1, BEACH_Y, 68.4), Vector3(-1.75, DECK_Y, 44.0), Vector3(1.75, DECK_Y, 32.0),
		Vector3(-1.75, DECK_Y, 17.5), Vector3(4.8, DECK_Y, 11.8), Vector3(-19.0, BEACH_Y, 76.0),
		Vector3(21.5, BEACH_Y, 76.5), Vector3(-8.0, BEACH_Y, 79.0), Vector3(6.5, BEACH_Y, 80.5),
	]
	var pmm := MultiMesh.new()
	pmm.transform_format = MultiMesh.TRANSFORM_3D
	pmm.use_colors = true
	pmm.mesh = barrel_mesh
	pmm.instance_count = prop_spots.size()
	for i in prop_spots.size():
		var pp: Vector3 = prop_spots[i]
		var tilted := (i % 4 == 1)
		var rot := Vector3(PI * 0.5, rng.randf_range(0.0, TAU), 0.0) if tilted else Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
		var y_off := -0.10 if tilted else 0.0
		var b := Basis.from_euler(rot).scaled(Vector3.ONE * rng.randf_range(0.88, 1.18))
		pmm.set_instance_transform(i, Transform3D(b, pp + Vector3(0.0, y_off, 0.0)))
		var pcol := Color("#9e5c36") if i % 3 == 0 else (Color("#48697c") if i % 3 == 1 else Color("#73533a"))
		pmm.set_instance_color(i, pcol)

	var pmat := StandardMaterial3D.new()
	pmat.vertex_color_use_as_albedo = true
	pmat.roughness = 0.72
	var props := MultiMeshInstance3D.new()
	props.name = "BayHarbourProps"
	props.multimesh = pmm
	props.material_override = pmat
	add_child(props)

func _build_tier_props() -> void:
	_tier1_group = Node3D.new()
	_tier1_group.name = "Tier1FishingSlip"
	_tier1_group.visible = false
	add_child(_tier1_group)
	# Sculpted Blender wooden fishing skiff moored along west slip + hanging amber oil lantern on sign!
	var hull_m := _std(Color("#c94a36"), 0.72)
	var dory_glb := KitVisuals.build_hero_prop("fishing_skiff")
	if dory_glb != null:
		dory_glb.name = "Tier1FishingSkiffGLB"
		dory_glb.position = Vector3(-9.8, 0.05, 29.0)
		dory_glb.rotation.y = 0.14
		dory_glb.scale = Vector3.ONE * 1.05
		_tier1_group.add_child(dory_glb)
	else:
		var hull := SphereMesh.new()
		hull.radius = 1.0
		hull.height = 2.0
		var dory := MeshInstance3D.new()
		dory.mesh = hull
		dory.material_override = hull_m
		dory.scale = Vector3(1.25, 0.62, 3.6)
		dory.position = Vector3(-9.8, 0.15, 29.0)
		dory.rotation.y = 0.14
		_tier1_group.add_child(dory)
		_box(_tier1_group, Vector3(1.85, 0.12, 3.2), Vector3(-9.8, 0.52, 29.0), _timber, Vector3(0, 0.14, 0))
	_box(_tier1_group, Vector3(0.32, 0.38, 0.32), Vector3(-3.4, BEACH_Y + 3.5, 54.0), _glass_lit)

	_tier2_group = Node3D.new()
	_tier2_group.name = "Tier2SeaplaneWharf"
	_tier2_group.visible = false
	add_child(_tier2_group)
	# Fairway golden channel beacons welcoming incoming seaplanes + Wharf pennant flag + festoons!
	for bx in [-18.0, 20.0]:
		for bz in [-26.0, -56.0]:
			_cyl(_tier2_group, 0.48, 0.65, 1.1, Vector3(bx, 0.25, bz), _rust, 8)
			_cyl(_tier2_group, 0.14, 0.16, 1.9, Vector3(bx, 1.5, bz), hull_m, 6)
			_box(_tier2_group, Vector3(0.45, 0.50, 0.45), Vector3(bx, 2.55, bz), _glass_lit)
	# Tall Wharf T-Head brass pennant mast + string of festoon lanterns overhead
	_cyl(_tier2_group, 0.08, 0.12, 7.6, Vector3(5.6, DECK_Y + 3.8, 6.2), _timber, 7)
	_box(_tier2_group, Vector3(2.4, 0.85, 0.06), Vector3(6.8, DECK_Y + 7.0, 6.2), _std(Palette.VERMILION, 0.8))
	for zi in 7:
		var zf := 12.0 + float(zi) * 6.0
		_box(_tier2_group, Vector3(0.24, 0.28, 0.24), Vector3(-1.85, DECK_Y + 3.1, zf), _glass_lit)

	_tier3_group = Node3D.new()
	_tier3_group.name = "Tier3TradingPort"
	_tier3_group.visible = false
	add_child(_tier3_group)
	# Moored Archipelago Cargo Barge + twin harbor entrance Lighthouse Beacons + Merchant Pennants!
	var barge := _box(_tier3_group, Vector3(5.2, 1.8, 13.5), Vector3(26.0, 0.45, -10.0), _timber, Vector3(0, -0.22, 0))
	_box(barge, Vector3(3.8, 1.4, 7.0), Vector3(0, 1.3, 1.0), _std(Palette.SAIL, 0.85))
	_box(barge, Vector3(1.6, 1.4, 1.8), Vector3(0, 1.6, -4.2), _std(Palette.VERMILION, 0.8))
	_box(barge, Vector3(0.36, 0.42, 0.36), Vector3(0, 2.75, -4.2), _glass_lit)
	for lx in [-32.0, 32.0]:
		_cyl(_tier3_group, 0.65, 0.95, 5.5, Vector3(lx, 2.5, -52.0), _rust, 8)
		_box(_tier3_group, Vector3(0.75, 0.95, 0.75), Vector3(lx, 5.7, -52.0), _glass_lit)

	_tier4_group = Node3D.new()
	_tier4_group.name = "Tier5SkyHarbour"
	_tier4_group.visible = false
	add_child(_tier4_group)
	# Twin illuminated Sky-Approach Channel Pylons & Admiralty Pennant Masts along Lookout Ridge
	for cx in [-46.0, 46.0]:
		_cyl(_tier4_group, 0.55, 0.92, 16.0, Vector3(cx, 7.6, -98.0), _rust, 8)
		_box(_tier4_group, Vector3(1.1, 1.2, 1.1), Vector3(cx, 16.2, -98.0), _glass_lit)
		_box(_tier4_group, Vector3(0.18, 0.9, 3.2), Vector3(cx, 14.5, -96.2), _std(Palette.VERMILION, 0.8))
	for px in [8.2, 15.8]:
		_cyl(_tier4_group, 0.14, 0.16, 4.5, Vector3(px, LOOKOUT_Y + 2.2, 91.5), _timber_dark, 6)
		_box(_tier4_group, Vector3(0.10, 0.75, 1.9), Vector3(px, LOOKOUT_Y + 4.1, 90.4), _std(Palette.VERMILION, 0.8))

func set_tier_state(tier: String) -> void:
	if _active_tier == tier:
		return
	_active_tier = tier
	var lit := tier != "derelict_cove"
	var lmat: Material = _glass_lit if lit else _glass_dead
	for m in _wharf_lanterns:
		if m != null and is_instance_valid(m):
			m.material_override = lmat
	if _tier1_group != null:
		_tier1_group.visible = lit
	if _loading_edge_group != null:
		_loading_edge_group.visible = lit
	if _tier2_group != null:
		_tier2_group.visible = tier in ["seaplane_wharf", "trading_port", "sky_harbour"]
	if _tier3_group != null:
		_tier3_group.visible = tier in ["trading_port", "sky_harbour"]
	if _tier4_group != null:
		_tier4_group.visible = (tier == "sky_harbour")

func _build_sea_ladder() -> void:
	# Rusted iron & oak Sea Ladder bolted to west side of Wharf T-Head down into swim water.
	var lad := Node3D.new()
	lad.name = "WharfSeaLadder"
	lad.position = Vector3(-6.55, 0.0, 9.5)
	add_child(lad)
	for sz in [-0.32, 0.32]:
		_cyl(lad, 0.045, 0.045, 2.45, Vector3(-0.08, 0.55, sz), _rust, 6)
		_box(lad, Vector3(0.32, 0.06, 0.06), Vector3(0.08, DECK_Y + 0.72, sz), _rust)
	for ri in 7:
		var ry := -0.30 + float(ri) * 0.32
		_cyl(lad, 0.032, 0.032, 0.68, Vector3(-0.08, ry, 0.0), _timber, 6, Vector3(PI * 0.5, 0.0, 0.0))

func _build_cliff_lookout_and_net() -> void:
	# Elevated cliffside timber Lookout Deck + hempen Cargo Rope Net rising from First Light Beach.
	var tower := Node3D.new()
	tower.name = "CliffLookoutDeck"
	add_child(tower)
	# Heavy timber stilt posts anchored into the slope at rear edge of First Light Beach.
	for cx in [7.8, 12.0, 16.2]:
		for cz in [85.6, 89.2, 92.6]:
			_cyl(tower, 0.24, 0.29, LOOKOUT_Y + 2.2, Vector3(cx, (LOOKOUT_Y - 1.2) * 0.5, cz), _timber_dark, 7)
	# Cross-bracing X-timbers for industrial Ghibli rigging character.
	for cx in [7.8, 16.2]:
		_box(tower, Vector3(0.18, 9.8, 0.18), Vector3(cx, LOOKOUT_Y * 0.5, 89.0), _timber, Vector3(0.62, 0.0, 0.0))
		_box(tower, Vector3(0.18, 9.8, 0.18), Vector3(cx, LOOKOUT_Y * 0.5, 89.0), _timber, Vector3(-0.62, 0.0, 0.0))
	# Lookout platform deck (x: 7.5..16.5, z: 85.4..92.8, y: LOOKOUT_Y)
	for pi in 8:
		_box(tower, Vector3(9.2, 0.22, 0.88), Vector3(12.0, LOOKOUT_Y - 0.11, 85.8 + float(pi) * 0.96), _timber if pi % 2 == 0 else _timber_dark)
	# Perimeter railings leaving center cargo-net opening (x: 10.6..13.4 at z = 85.5) clear!
	for rx in [7.7, 10.5, 13.5, 16.3]:
		_box(tower, Vector3(0.16, 1.05, 0.16), Vector3(rx, LOOKOUT_Y + 0.52, 85.55), _timber_dark)
	_box(tower, Vector3(2.9, 0.10, 0.12), Vector3(9.1, LOOKOUT_Y + 0.98, 85.55), _timber)
	_box(tower, Vector3(2.9, 0.10, 0.12), Vector3(14.9, LOOKOUT_Y + 0.98, 85.55), _timber)
	# Small weatherproof pulley davit & warm brass watch lantern on top corner of Lookout.
	_cyl(tower, 0.09, 0.11, 2.8, Vector3(15.6, LOOKOUT_Y + 1.4, 86.2), _rust, 8)
	var watch_glow := _std(Palette.AMBER_GLOW, 0.35, 0.0)
	watch_glow.emission_enabled = true
	watch_glow.emission = Palette.AMBER_GLOW
	watch_glow.emission_energy_multiplier = 2.0
	_box(tower, Vector3(0.32, 0.40, 0.32), Vector3(15.6, LOOKOUT_Y + 2.65, 86.2), watch_glow)
	# Woven Cargo Rope Net running from beach up to LOOKOUT_Y at x = 12.0, z = 85.2
	var net := Node3D.new()
	net.name = "CliffCargoNet"
	net.position = Vector3(12.0, 0.0, 85.18)
	add_child(net)
	for vx in [-1.25, -0.75, -0.25, 0.25, 0.75, 1.25]:
		_cyl(net, 0.042, 0.045, LOOKOUT_Y - BEACH_Y + 0.8, Vector3(vx, (LOOKOUT_Y + BEACH_Y) * 0.5, 0.0), _rope, 6)
	var rungs := 16
	for ri in rungs + 1:
		var ry := BEACH_Y + 0.2 + (LOOKOUT_Y - BEACH_Y) * (float(ri) / float(rungs))
		_cyl(net, 0.040, 0.040, 2.65, Vector3(0.0, ry, 0.0), _rope, 6, Vector3(0.0, 0.0, PI * 0.5))
	# Aircraft solid for main lookout pilings
	_solid(Vector3(9.4, LOOKOUT_Y, 7.6), Vector3(12.0, LOOKOUT_Y * 0.5, 89.2))

func _build_carry_crates() -> void:
	carry_crates.clear()
	var specs := [
		{"id": "wharf_crate", "label": "Timber Supply Crate", "pos": Vector3(3.8, DECK_Y, 10.2), "col": Color("#8b633c"), "yield": {"driftwood": 3}},
		{"id": "beach_crate", "label": "Copper Salvage Crate", "pos": Vector3(-8.5, BEACH_Y, 64.5), "col": Color("#7c4e36"), "yield": {"brass": 1, "scrap": 1}},
		{"id": "lookout_crate", "label": "Lantern Oil Crate", "pos": Vector3(14.0, LOOKOUT_Y, 89.2), "col": Color("#5d6a49"), "yield": {"brass": 1, "driftwood": 1}},
	]
	for sp in specs:
		var cr := Node3D.new()
		cr.name = str(sp["id"])
		cr.position = sp["pos"]
		add_child(cr)
		var wood := _std(sp["col"], 0.78)
		_box(cr, Vector3(0.76, 0.64, 0.76), Vector3(0, 0.32, 0), wood)
		_box(cr, Vector3(0.80, 0.09, 0.80), Vector3(0, 0.60, 0), _rust)
		_box(cr, Vector3(0.80, 0.09, 0.80), Vector3(0, 0.06, 0), _rust)
		for cx in [-0.36, 0.36]:
			for cz in [-0.36, 0.36]:
				_box(cr, Vector3(0.08, 0.66, 0.08), Vector3(cx, 0.33, cz), _rust)
		carry_crates.append({
			"id": str(sp["id"]),
			"label": str(sp["label"]),
			"node": cr,
			"world_pos": CENTER + (sp["pos"] as Vector3),
			"held": false,
			"yield": (sp["yield"] as Dictionary).duplicate(),
		})
