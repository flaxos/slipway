extends Node3D
## Sprint P8 + Living Archipelago Sprint 07 ("Two wakes") ·
## Exclusive Owned Aircraft Fleet (Albatross, Moth, Gannet Mk.II, Sovereign-6),
## Per-Hull Berths, Wear & Hangar Maintenance, Exclusive Pilot Duty,
## Finite Surveyed Scheduled Journeys (8-stage state machine), Strip-to-Strip Crown Express,
## Standing Order Guardrails, Divert / Take Over / Relief, and Near/Distant Visibility Parity.

const WorldSign = preload("res://game/rendering/world_sign.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const WrensLayout = preload("res://game/world/wrens_grotto_layout.gd")
const KilnLayout = preload("res://game/world/kiln_bay_layout.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const BayArchipelagoGrowth = preload("res://game/bay/bay_archipelago_growth.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const Palette = preload("res://game/palette.gd")

const CYCLE_SECONDS := 18.0
const SERVICE_DUE_ROTATIONS := 3
const SERVICE_SLOW_MULT := 0.78      ## Worn hull flies slower limited duty — NEVER disables mid-air!
const MAINT_DURATION_S := 6.0
const FUEL_DRUM_CASH_FALLBACK := 4
const EXPRESS_BONUS_SCRIP := 10
const NEAR_VISIBILITY_RADIUS_M := 950.0

const CRAFT_SPECS := {
	"albatross": {
		"name": "Albatross",
		"role": "Balanced 2-Pod Utility",
		"glb": "res://game/assets/aircraft/albatross.glb",
		"cost_scrip": 0,
		"summary": "Balanced Twin-Boom Flying Boat · 214 km/h · 2 Sling Pods",
		"sling_cap": 2,
		"ai_speed_mult": 1.0,
		"ai_yield_mult": 1,
		"crown_strip_ok": false,
		"express_capable": false,
		"tuning": {
			"thrust_scale": 1.0,
			"water_drag_scale": 1.0,
			"step_enter_speed": 19.0,
			"step_exit_speed": 16.0,
			"max_speed": 72.0,
			"smooth_vs_limit": 3.8,
			"outfit_mass_kg": 0.0,
			"green_boost_scale": 1.0,
			"turn_scale": 1.0,
		},
	},
	"moth": {
		"name": "Moth",
		"role": "STOL Short-Strip Courier",
		"glb": "res://game/assets/aircraft/moth.glb",
		"cost_scrip": 30,
		"summary": "Agile STOL Courier · Short Strips · 240 km/h · +15% Speed",
		"sling_cap": 2,
		"ai_speed_mult": 1.15,
		"ai_yield_mult": 1,
		"crown_strip_ok": true,
		"express_capable": false,
		"tuning": {
			"thrust_scale": 1.12,
			"water_drag_scale": 0.92,
			"step_enter_speed": 16.0,
			"step_exit_speed": 13.5,
			"max_speed": 76.0,
			"smooth_vs_limit": 4.4,
			"outfit_mass_kg": -600.0,
			"green_boost_scale": 1.0,
			"turn_scale": 1.24,
		},
	},
	"gannet": {
		"name": "Gannet Mk.II",
		"role": "Timed Express Racer",
		"glb": "res://game/assets/aircraft/gannet.glb",
		"cost_scrip": 42,
		"summary": "High-Speed Twin-Float Express · 281 km/h · Timed Bonus",
		"sling_cap": 2,
		"ai_speed_mult": 1.38,
		"ai_yield_mult": 1,
		"crown_strip_ok": true,
		"express_capable": true,
		"tuning": {
			"thrust_scale": 1.48,
			"water_drag_scale": 0.82,
			"step_enter_speed": 18.0,
			"step_exit_speed": 15.0,
			"max_speed": 92.0,
			"smooth_vs_limit": 4.1,
			"outfit_mass_kg": -300.0,
			"green_boost_scale": 1.10,
			"turn_scale": 1.32,
		},
	},
	"sovereign": {
		"name": "Sovereign-6",
		"role": "Heavy 4-Pod Clipper",
		"glb": "res://game/assets/aircraft/sovereign.glb",
		"cost_scrip": 60,
		"summary": "Heavy Quad-Diesel Clipper · 4 Pods · 2x Water Haul (No Short Strips)",
		"sling_cap": 4,
		"ai_speed_mult": 0.88,
		"ai_yield_mult": 2,
		"crown_strip_ok": false,
		"express_capable": false,
		"tuning": {
			"thrust_scale": 1.08,
			"water_drag_scale": 1.08,
			"step_enter_speed": 21.0,
			"step_exit_speed": 18.0,
			"max_speed": 66.0,
			"smooth_vs_limit": 3.6,
			"outfit_mass_kg": 1600.0,
			"green_boost_scale": 1.0,
			"turn_scale": 0.78,
		},
	},
}

static func spec_for(craft_id: String) -> Dictionary:
	return CRAFT_SPECS.get(craft_id, CRAFT_SPECS["albatross"])

static func tuning_for(craft_id: String) -> Dictionary:
	var sp: Dictionary = spec_for(craft_id)
	return (sp.get("tuning", {}) as Dictionary)

static func sling_cap_for(craft_id: String) -> int:
	return int(spec_for(craft_id).get("sling_cap", 2))

## Surveyed regional aircraft routes replacing legacy fixed-yield infinite dispatch.
## Every route debits real outbound materials/scrip & fuel, consumes finite seller stock at destination,
## and moves physical cargo along surveyed terrain-clear waypoints.
const ROUTES := [
	{
		"hub_id": "jacks",
		"name": "Barnacle Jack's Yard",
		"route_kind": "water",
		"origin_id": "first_light",
		"dest_berth": "jacks_yard",
		"dest": Vector3(4.0, 2.0, 22.0),
		"waypoints": [
			Vector3(-316.0, 2.0, 602.0),
			Vector3(-310.0, 24.0, 480.0),
			Vector3(-190.0, 42.0, 280.0),
			Vector3(-55.0, 32.0, 118.0),
			Vector3(4.0, 2.0, 22.0),
		],
		"base_flight_s": 13.5,
		"outbound_per_lot": {"rope": 1},
		"outbound_scrip_per_lot": 0,
		"return_per_lot": {"driftwood": 4},
		"hub_stock_key": "timber_lots",
		"pilot_share": 3,
		"express_window_s": 11.5,
		"yield": {"driftwood": 4},
	},
	{
		"hub_id": "wrens",
		"name": "Wren's Grotto",
		"route_kind": "water",
		"origin_id": "first_light",
		"dest_berth": "wrens_cove",
		"dest": Vector3(96.0, 2.0, -318.0),
		"waypoints": [
			Vector3(-316.0, 2.0, 602.0),
			Vector3(-310.0, 32.0, 480.0),
			Vector3(-120.0, 62.0, 160.0),
			Vector3(160.0, 62.0, -90.0),
			Vector3(245.0, 26.0, -310.0),
			Vector3(96.0, 2.0, -318.0),
		],
		"base_flight_s": 17.4,
		"outbound_per_lot": {"planks": 2},
		"outbound_scrip_per_lot": 0,
		"return_per_lot": {"caldera_silk": 2},
		"hub_stock_key": "silk_lots",
		"pilot_share": 4,
		"express_window_s": 14.5,
		"yield": {"caldera_silk": 2},
	},
	{
		"hub_id": "kiln",
		"name": "Kiln Bay",
		"route_kind": "water",
		"origin_id": "first_light",
		"dest_berth": "kiln_quay",
		"dest": Vector3(1120.0, 2.0, -262.0),
		"waypoints": [
			Vector3(-316.0, 2.0, 602.0),
			Vector3(-310.0, 32.0, 480.0),
			Vector3(-120.0, 64.0, 220.0),
			Vector3(473.0, 48.0, -239.0),
			Vector3(865.0, 22.0, -252.0),
			Vector3(1120.0, 2.0, -262.0),
		],
		"base_flight_s": 18.0,
		"outbound_per_lot": {},
		"outbound_scrip_per_lot": 12,
		"return_per_lot": {"volcanic_ore": 2},
		"hub_stock_key": "ore_bins",
		"pilot_share": 5,
		"express_window_s": 14.2,
		"yield": {"volcanic_ore": 2},
	},
	{
		"hub_id": "crown_express",
		"name": "Crown Strip Express (Wren's <-> Kiln Crown)",
		"route_kind": "crown_strip",
		"origin_id": "wrens_crown",
		"dest_berth": "kiln_crown",
		"dest": Vector3(1242.0, 113.0, -530.0),
		"waypoints": [
			Vector3(-316.0, 2.0, 602.0),
			Vector3(-310.0, 32.0, 480.0),
			Vector3(-140.0, 74.0, 60.0),
			Vector3(-45.0, 62.0, -366.0),
			Vector3(44.0, 41.0, -366.0),
			Vector3(-35.0, 98.0, -450.0),
			Vector3(380.0, 154.0, -520.0),
			Vector3(980.0, 148.0, -530.0),
			Vector3(1242.0, 117.0, -530.0),
		],
		"base_flight_s": 15.6,
		"outbound_per_lot": {"scrap": 2, "fittings": 1},
		"outbound_scrip_per_lot": 0,
		"return_per_lot": {"volcanic_ore": 2},
		"hub_stock_key": "ore_bins",
		"pilot_share": 6,
		"express_window_s": 13.0,
		"yield": {"volcanic_ore": 2},
	},
]

static func route_spec_for(hub_id: String) -> Dictionary:
	for r in ROUTES:
		if str(r["hub_id"]) == hub_id:
			return r
	return {}

var ai_pilots: Array[Dictionary] = []
var parked_nodes: Array[Node3D] = []
var second_berth_root: Node3D
var second_berth_pos := FirstLightBay.CENTER + Vector3(36.0, 0.85, 24.0)
var hangar_props_root: Node3D
var maint_trestle_node: Node3D
var maint_spark_node: MeshInstance3D
var maint_label: Label3D
var chart_stand_node: Node3D

var deliveries_total := 0
var last_delivery_msg := ""
var event_log: Array[Dictionary] = []
## "auto" (normal player distance <= 950m) | "near" | "distant" (for visibility parity testing!)
var visibility_mode := "auto"

var _parked_root: Node3D
var _ai_root: Node3D
var _npr = null

func setup(npr_pipeline) -> void:
	_npr = npr_pipeline
	_parked_root = Node3D.new()
	_parked_root.name = "ParkedFleet"
	add_child(_parked_root)
	_ai_root = Node3D.new()
	_ai_root.name = "AISupplyPilots"
	add_child(_ai_root)
	_build_second_overnight_berth()
	_build_hangar_yard_props()

func _build_second_overnight_berth() -> void:
	second_berth_root = Node3D.new()
	second_berth_root.name = "SecondOvernightBerth"
	second_berth_root.position = Vector3(second_berth_pos.x, 0.0, second_berth_pos.z)
	second_berth_root.visible = false
	add_child(second_berth_root)
	var timber := StandardMaterial3D.new()
	timber.albedo_color = Color("#6b4f38")
	timber.roughness = 0.82
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("#343d44")
	iron.metallic = 0.45
	iron.roughness = 0.55
	var vermilion := StandardMaterial3D.new()
	vermilion.albedo_color = Color("#c44a32")
	vermilion.roughness = 0.72
	var lamp_m := StandardMaterial3D.new()
	lamp_m.albedo_color = Palette.AMBER_GLOW
	lamp_m.emission_enabled = true
	lamp_m.emission = Palette.AMBER_GLOW
	lamp_m.emission_energy_multiplier = 2.0
	var boom := MeshInstance3D.new()
	var bbm := BoxMesh.new()
	bbm.size = Vector3(1.1, 0.36, 9.6)
	boom.mesh = bbm
	boom.material_override = timber
	boom.position = Vector3(-6.2, 0.32, 0.0)
	second_berth_root.add_child(boom)
	for pz in [-4.2, 4.2]:
		var pile := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.24
		cm.bottom_radius = 0.28
		cm.height = 3.2
		cm.radial_segments = 8
		pile.mesh = cm
		pile.material_override = iron
		pile.position = Vector3(-6.2, 1.1, pz)
		second_berth_root.add_child(pile)
	var buoy := MeshInstance3D.new()
	var bcm := CylinderMesh.new()
	bcm.top_radius = 0.42
	bcm.bottom_radius = 0.54
	bcm.height = 1.4
	bcm.radial_segments = 10
	buoy.mesh = bcm
	buoy.material_override = vermilion
	buoy.position = Vector3(-6.2, 2.4, -4.2)
	second_berth_root.add_child(buoy)
	var lamp := MeshInstance3D.new()
	var lbm := BoxMesh.new()
	lbm.size = Vector3(0.42, 0.48, 0.42)
	lamp.mesh = lbm
	lamp.material_override = lamp_m
	lamp.position = Vector3(-6.2, 3.25, -4.2)
	second_berth_root.add_child(lamp)
	var omni := OmniLight3D.new()
	omni.light_color = Palette.AMBER_GLOW
	omni.light_energy = 1.4
	omni.omni_range = 10.0
	omni.position = Vector3(-6.2, 3.4, -4.2)
	second_berth_root.add_child(omni)
	var lbl := WorldSign.new()
	lbl.text = "OVERNIGHT BERTH #2 · HANGAR SLIP"
	lbl.font_size = 36
	lbl.pixel_size = 0.0085
	lbl.modulate = Color("#ffe394")
	lbl.position = Vector3(-6.2, 4.4, -4.2)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	second_berth_root.add_child(lbl)
	if _npr != null:
		_npr.convert_subtree(second_berth_root)

func _build_hangar_yard_props() -> void:
	## Sprint 07 · Visible Maintenance Gantry Trestle + Welding Sparks + Fleet Dispatch Chart Stand beside Hangar Slip!
	hangar_props_root = Node3D.new()
	hangar_props_root.name = "HangarMaintenanceAndChart"
	hangar_props_root.visible = false
	add_child(hangar_props_root)

	maint_trestle_node = KitVisuals.build_hero_prop("hangar_maint_trestle")
	if maint_trestle_node == null:
		maint_trestle_node = Node3D.new()
	maint_trestle_node.name = "HangarMaintTrestleGLB"
	maint_trestle_node.position = Vector3(-7.6, 0.0, 0.6)
	hangar_props_root.add_child(maint_trestle_node)

	maint_spark_node = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	maint_spark_node.mesh = sm
	var sp_mat := StandardMaterial3D.new()
	sp_mat.albedo_color = Color("#48e8ff")
	sp_mat.emission_enabled = true
	sp_mat.emission = Color("#36dcff")
	sp_mat.emission_energy_multiplier = 2.4
	sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	maint_spark_node.material_override = sp_mat
	maint_spark_node.position = Vector3(-7.6, 1.48, -1.20)
	var spark_mat_a := StandardMaterial3D.new()
	spark_mat_a.albedo_color = Color("#ffe08a")
	spark_mat_a.emission_enabled = true
	spark_mat_a.emission = Color("#ffba48")
	spark_mat_a.emission_energy_multiplier = 3.2
	spark_mat_a.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for sp_off in [
		[Vector3(0.42, 0.32, 0.28), Vector3(0.5, 0.8, 0.3)],
		[Vector3(-0.48, 0.22, 0.36), Vector3(-0.6, 0.4, 0.5)],
		[Vector3(0.32, -0.36, 0.48), Vector3(0.5, -0.5, 0.6)],
		[Vector3(-0.36, -0.32, -0.28), Vector3(-0.4, -0.6, -0.4)],
		[Vector3(0.56, -0.08, -0.22), Vector3(0.7, -0.2, -0.3)],
		[Vector3(-0.18, 0.50, -0.22), Vector3(-0.2, 0.9, -0.4)],
	]:
		var ray_m := MeshInstance3D.new()
		var rbm := BoxMesh.new()
		rbm.size = Vector3(0.055, 0.055, 0.58)
		ray_m.mesh = rbm
		ray_m.material_override = spark_mat_a
		ray_m.position = sp_off[0] as Vector3
		ray_m.look_at_from_position(sp_off[0] as Vector3, (sp_off[0] as Vector3) + (sp_off[1] as Vector3))
		maint_spark_node.add_child(ray_m)
	var weld_omni := OmniLight3D.new()
	weld_omni.light_color = Color("#6beeff")
	weld_omni.light_energy = 3.6
	weld_omni.omni_range = 10.0
	maint_spark_node.add_child(weld_omni)
	maint_spark_node.visible = false
	hangar_props_root.add_child(maint_spark_node)

	maint_label = WorldSign.new()
	maint_label.text = "HANGAR MAINTENANCE BAY · READY"
	maint_label.font_size = 28
	maint_label.pixel_size = 0.0085
	maint_label.outline_size = 7
	maint_label.outline_modulate = Color("#12191c")
	maint_label.modulate = Color("#ffe394")
	maint_label.position = Vector3(-7.6, 4.95, 0.6)
	maint_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hangar_props_root.add_child(maint_label)

	chart_stand_node = KitVisuals.build_hero_prop("fleet_dispatch_chart_board")
	if chart_stand_node == null:
		chart_stand_node = Node3D.new()
	chart_stand_node.name = "FleetDispatchChartStandGLB"
	chart_stand_node.position = Vector3(-2.6, 0.0, -4.6)
	chart_stand_node.rotation.y = PI - 0.18
	hangar_props_root.add_child(chart_stand_node)

	if _npr != null:
		_npr.convert_subtree(hangar_props_root)

static var _craft_templates: Dictionary = {}

static func clear_static_caches() -> void:
	_craft_templates.clear()

static func _set_owner_recursive(node: Node, owner_node: Node) -> void:
	for c in node.get_children():
		c.owner = owner_node
		_set_owner_recursive(c, owner_node)

static func load_craft_model(craft_id: String, props_out: Array[Node3D]) -> Node3D:
	var sp: Dictionary = CRAFT_SPECS.get(craft_id, CRAFT_SPECS["albatross"])
	var path := str(sp["glb"])
	var root := Node3D.new()
	root.name = "Model_" + craft_id
	var loaded: Node3D = null
	if _craft_templates.has(path):
		var tmpl := _craft_templates[path] as PackedScene
		if tmpl != null:
			loaded = tmpl.instantiate() as Node3D
	else:
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(path, st) == OK:
			var parsed := doc.generate_scene(st) as Node3D
			if parsed != null:
				for detail in parsed.find_children("CloseDetail*", "MeshInstance3D", true, false):
					detail.visibility_range_end = 90.0
					detail.visibility_range_end_margin = 12.0
				_set_owner_recursive(parsed, parsed)
				var packed := PackedScene.new()
				if packed.pack(parsed) == OK:
					_craft_templates[path] = packed
					loaded = packed.instantiate() as Node3D
					parsed.free()
				else:
					loaded = parsed
	if loaded != null:
		root.add_child(loaded)
		for candidate in loaded.find_children("Prop*", "Node3D", true, false):
			if not candidate.name.contains("_"):
				props_out.append(candidate)
	return root

static func ensure_hull_states(save) -> void:
	if save == null:
		return
	for cid_v in save.owned_craft:
		var cid := str(cid_v)
		if not save.hull_states.has(cid):
			save.hull_states[cid] = {
				"berth_id": "first_light_slip" if cid == str(save.craft_id) else "first_light_berth2",
				"rotations": 0,
				"service_due": false,
				"in_maintenance": false,
				"maint_left_s": 0.0,
				"last_pilot_id": "",
				"maint_crew_id": "",
			}
		elif not (save.hull_states[cid] as Dictionary).has("maint_crew_id"):
			(save.hull_states[cid] as Dictionary)["maint_crew_id"] = ""

static func hull_state(save, craft_id: String) -> Dictionary:
	ensure_hull_states(save)
	if save == null or not save.hull_states.has(craft_id):
		return {"berth_id": "first_light_slip", "rotations": 0, "service_due": false, "in_maintenance": false, "maint_left_s": 0.0, "last_pilot_id": "", "maint_crew_id": ""}
	return save.hull_states[craft_id] as Dictionary

static func active_route_for_craft(save, craft_id: String) -> Dictionary:
	if save == null:
		return {}
	for r_raw in save.supply_routes:
		if not r_raw is Dictionary:
			continue
		var r: Dictionary = r_raw
		if str(r.get("craft_id", "")) == craft_id and not (str(r.get("stage", "outbound")) in ["paused", "relieved"]):
			return r
	return {}

static func is_craft_ai_locked(save, craft_id: String) -> bool:
	return not active_route_for_craft(save, craft_id).is_empty()

static func idle_playable_hulls(save) -> Array[String]:
	var out: Array[String] = []
	if save == null:
		return out
	ensure_hull_states(save)
	for cid_v in save.owned_craft:
		var cid := str(cid_v)
		if is_craft_ai_locked(save, cid):
			continue
		if bool(hull_state(save, cid).get("in_maintenance", false)):
			continue
		out.append(cid)
	return out

static func free_pilot_ids(save) -> Array[String]:
	var out: Array[String] = []
	if save == null:
		return out
	var flying := BayVisitors.active_flight_pilot_ids(save)
	var maint := BayVisitors.active_maint_crew_ids(save)
	var sky_ops := BayVisitors.active_skycar_operator_ids(save)
	var sky_pax := BayVisitors.active_skycar_passenger_ids(save)
	var pioneers := BayVisitors.active_pioneer_crew_ids(save)
	for r_raw in save.residents:
		if not r_raw is Dictionary:
			continue
		var rid := str((r_raw as Dictionary).get("id", ""))
		if not rid.is_empty() and not flying.has(rid) and not maint.has(rid) and not sky_ops.has(rid) and not sky_pax.has(rid) and not pioneers.has(rid):
			out.append(rid)
	return out

static func resident_name_for(save, pilot_id: String) -> String:
	if save == null or pilot_id.is_empty():
		return "Unassigned"
	for r_raw in save.residents:
		if r_raw is Dictionary and str((r_raw as Dictionary).get("id", "")) == pilot_id:
			return str((r_raw as Dictionary).get("name", pilot_id))
	return pilot_id

func near_hangar(foot_pos: Vector3, bay_builder) -> bool:
	if bay_builder == null:
		return false
	for rec in bay_builder.pieces_with_tag("hangar"):
		var p: Vector3 = rec["pos"]
		if absf(p.y - foot_pos.y) <= 3.0 and Vector2(p.x - foot_pos.x, p.z - foot_pos.z).length() <= 7.5:
			return true
	return false

func buy_or_select_craft(craft_id: String, save, bay_builder) -> Dictionary:
	if not CRAFT_SPECS.has(craft_id) or save == null:
		return {"ok": false, "reason": "Unknown aircraft"}
	if bay_builder == null or bay_builder.count_with_tag("hangar") < 1:
		return {"ok": false, "reason": "Build Twin Seaplane Hangar first!"}
	ensure_hull_states(save)
	if is_craft_ai_locked(save, craft_id):
		return {"ok": false, "reason": "%s is currently out on an AI flight — Take Over [T] or wait for return!" % str(CRAFT_SPECS[craft_id]["name"])}
	if bool(hull_state(save, craft_id).get("in_maintenance", false)):
		return {"ok": false, "reason": "%s is up on the Hangar Maintenance Trestle (%.0fs left)." % [str(CRAFT_SPECS[craft_id]["name"]), float(hull_state(save, craft_id).get("maint_left_s", 0.0))]}
	var sp: Dictionary = CRAFT_SPECS[craft_id]
	var action := "selected"
	if not craft_id in save.owned_craft:
		var cost := int(sp["cost_scrip"])
		if int(save.scrip) < cost:
			return {"ok": false, "reason": "Need %d scrip to commission %s" % [cost, str(sp["name"])]}
		save.scrip -= cost
		save.owned_craft.append(craft_id)
		ensure_hull_states(save)
		action = "commissioned"
	var prev_cid := str(save.craft_id)
	if prev_cid != craft_id and save.hull_states.has(prev_cid) and not is_craft_ai_locked(save, prev_cid) and not bool(hull_state(save, prev_cid).get("in_maintenance", false)):
		(save.hull_states[prev_cid] as Dictionary)["berth_id"] = "first_light_berth2"
	save.craft_id = craft_id
	(save.hull_states[craft_id] as Dictionary)["berth_id"] = "first_light_slip"
	return {"ok": true, "action": action, "name": str(sp["name"]), "msg": "%s %s (%s) at First Light Slip!" % [action.capitalize(), str(sp["name"]), str(sp["summary"])]}

func attempt_manual_unload_ai_hull(craft_id: String, save) -> Dictionary:
	## Sprint 07 · Prevents manual double-unloading an AI-assigned hull (even on exact arrival tick!).
	if is_craft_ai_locked(save, craft_id):
		var rt := active_route_for_craft(save, craft_id)
		return {"ok": false, "reason": "%s manifest is locked to AI flight (%s · %s) — cannot double-unload manually!" % [
			str(spec_for(craft_id)["name"]), str(rt.get("hub_id", "")), str(rt.get("stage", "")),
		]}
	return {"ok": true}

func _check_and_debit_leg_inputs(route_spec: Dictionary, craft_id: String, save, hubs, min_home_stock := 0, max_buy_price := 0, min_margin := 0) -> Dictionary:
	## Validates finite home outbound stock, fuel, and finite destination stock BEFORE booking/launching a rotation!
	var sp_c: Dictionary = spec_for(craft_id)
	var lot_mult: int = maxi(1, int(sp_c.get("ai_yield_mult", 1)))
	var hid := str(route_spec["hub_id"])
	var actual_hub := "kiln" if hid == "crown_express" else hid

	# Check finite destination hub stock so we NEVER conjure goods out of an empty hub!
	var hs: Dictionary = NeighbourHubs.ensure_hub_state(save, actual_hub)
	var stock_key := str(route_spec.get("hub_stock_key", ""))
	var avail_lots := 2
	if not hs.is_empty() and not stock_key.is_empty():
		var raw_s := int(hs.get(stock_key, 2))
		if stock_key == "ore_bins":
			avail_lots = raw_s / 2
		else:
			avail_lots = raw_s
	if avail_lots < 1:
		return {"ok": false, "reason": "%s has 0 available %s — paused until next shift restock!" % [str(route_spec["name"]), stock_key.replace("_", " ")]}
	if hid == "crown_express" and int(hs.get("open_orders", 0)) < 1:
		return {"ok": false, "reason": "Kiln Crown has 0 open parts orders — paused until next shift restock!"}
	var booked_lots := mini(lot_mult, avail_lots)

	# Outbound physical goods & scrip reserve
	var out_req: Dictionary = {}
	var base_out: Dictionary = route_spec.get("outbound_per_lot", {})
	for k in base_out:
		var need: int = int(base_out[k]) * booked_lots
		var have: int = int(save.resources.get(k, 0))
		if have - need < min_home_stock:
			return {"ok": false, "reason": "Keep %d %s reserve at home (have %d, need %d)" % [min_home_stock, str(k).replace("_", " "), have, need]}
		out_req[str(k)] = need

	var scrip_req: int = int(route_spec.get("outbound_scrip_per_lot", 0)) * booked_lots
	if max_buy_price > 0 and scrip_req > max_buy_price * booked_lots:
		return {"ok": false, "reason": "Lot price %d exceeds standing max buy %d scrip" % [scrip_req, max_buy_price * booked_lots]}
	# Margin guardrail check (when selling parts or buying ore)
	var pilot_sh: int = int(route_spec.get("pilot_share", 4))
	var est_fuel_cash := 0 if int(save.fuel_drums) >= 1 else FUEL_DRUM_CASH_FALLBACK
	var est_val := booked_lots * (48 if hid == "wrens" else (36 if hid in ["kiln", "crown_express"] else 28))
	var est_margin := est_val - scrip_req - est_fuel_cash - pilot_sh
	if min_margin > 0 and est_margin < min_margin:
		return {"ok": false, "reason": "Projected margin %d scrip below standing min %d scrip" % [est_margin, min_margin]}

	if int(save.scrip) < scrip_req + est_fuel_cash:
		return {"ok": false, "reason": "Need %d scrip (%d cargo reserve + %d fuel) to dispatch %s" % [scrip_req + est_fuel_cash, scrip_req, est_fuel_cash, str(sp_c["name"])]}

	# Atomic debit (only after all checks pass!)
	for k in out_req:
		save.resources[k] = int(save.resources[k]) - int(out_req[k])
	save.scrip -= scrip_req
	var used_drum := false
	if int(save.fuel_drums) >= 1:
		save.fuel_drums -= 1
		used_drum = true
	else:
		save.scrip -= FUEL_DRUM_CASH_FALLBACK
	return {
		"ok": true,
		"booked_lots": booked_lots,
		"outbound_cargo": out_req,
		"reserved_scrip": scrip_req,
		"used_drum": used_drum,
		"fuel_cash": 0 if used_drum else FUEL_DRUM_CASH_FALLBACK,
		"pilot_share": pilot_sh,
	}

func dispatch_supply_route(craft_id: String, hub_id: String, save, bay_builder, hubs = null, visitors = null, pilot_id := "", standing := true, min_home_stock := 0, max_buy_price := 0, min_margin := 0, clock := 0.0) -> Dictionary:
	if save == null or bay_builder == null:
		return {"ok": false, "reason": "No save"}
	if bay_builder.count_with_tag("hangar") < 1:
		return {"ok": false, "reason": "Build Twin Seaplane Hangar to dispatch pilots"}
	if save.residents.is_empty():
		return {"ok": false, "reason": "Recruit at least 1 resident crew before assigning pilot route"}
	if not craft_id in save.owned_craft:
		return {"ok": false, "reason": "Commission %s before dispatching it" % str(spec_for(craft_id)["name"])}
	ensure_hull_states(save)
	var sp_c: Dictionary = spec_for(craft_id)
	var rspec: Dictionary = route_spec_for(hub_id)
	if rspec.is_empty():
		return {"ok": false, "reason": "Unknown supply route: %s" % hub_id}

	# Reject hull already flying or in maintenance!
	if is_craft_ai_locked(save, craft_id):
		return {"ok": false, "reason": "%s is already running a supply flight!" % str(sp_c["name"])}
	if bool(hull_state(save, craft_id).get("in_maintenance", false)):
		return {"ok": false, "reason": "%s is currently in Hangar Maintenance!" % str(sp_c["name"])}

	# NEVER book the last playable hull!
	var idle_hulls := idle_playable_hulls(save)
	if idle_hulls.size() <= 1:
		return {"ok": false, "reason": "Cannot book your last playable hull (%s) — commission another aircraft so you always have a boat to fly!" % str(sp_c["name"])}
	if craft_id == str(save.craft_id) and save.has_vehicle_cargo("craft"):
		return {"ok": false, "reason": "Unload player cargo from %s before assigning it to an AI pilot!" % str(sp_c["name"])}

	# Strip-to-strip aircraft role & walkable last-mile lift gate (both Wren's & Kiln Crown!)
	if str(rspec["route_kind"]) == "crown_strip":
		if not bool(sp_c.get("crown_strip_ok", false)):
			return {"ok": false, "reason": "%s needs open-water turning room — use STOL Moth or Gannet Express for Crown Strips!" % str(sp_c["name"])}
		var kiln_hs: Dictionary = NeighbourHubs.ensure_hub_state(save, "kiln") if hubs != null else (save.hub_states.get("kiln", {}) as Dictionary)
		if not bool(kiln_hs.get("crown_lift_walked", false)):
			return {"ok": false, "reason": "Walk Kiln Crown Airfield and ride Kiln Crown Lift [F/Z] down to Kiln Quay before opening Crown Strip service!"}
		var wrens_hs_c: Dictionary = NeighbourHubs.ensure_hub_state(save, "wrens") if hubs != null else (save.hub_states.get("wrens", {}) as Dictionary)
		if not bool(wrens_hs_c.get("crown_walked", false)):
			return {"ok": false, "reason": "Walk Wren's Crown Strip or ride Wren's Cliff Funicular [F/Z] before opening Crown Strip Express!"}

	# Exclusive pilot assignment (forbids double-assigning Maren or any busy pilot/mechanic!)
	var flying_map := BayVisitors.active_flight_pilot_ids(save)
	var maint_map := BayVisitors.active_maint_crew_ids(save)
	var sky_ops_map := BayVisitors.active_skycar_operator_ids(save)
	var sky_pax_map := BayVisitors.active_skycar_passenger_ids(save)
	var pioneers_map := BayVisitors.active_pioneer_crew_ids(save)
	var chosen_pilot := pilot_id
	if not chosen_pilot.is_empty():
		var found_r := false
		for rr in save.residents:
			if str((rr as Dictionary).get("id", "")) == chosen_pilot:
				found_r = true
				break
		if not found_r:
			return {"ok": false, "reason": "Unknown resident pilot: %s" % chosen_pilot}
		if flying_map.has(chosen_pilot):
			return {"ok": false, "reason": "%s is already flying %s — cannot double-assign one pilot to two hulls!" % [resident_name_for(save, chosen_pilot), str((flying_map[chosen_pilot] as Dictionary).get("craft_id", "")).capitalize()]}
		if maint_map.has(chosen_pilot):
			return {"ok": false, "reason": "%s is currently servicing %s on the Maintenance Trestle!" % [resident_name_for(save, chosen_pilot), str(maint_map[chosen_pilot]).capitalize()]}
		if sky_ops_map.has(chosen_pilot):
			return {"ok": false, "reason": "%s is operating %s — relieve them at the Skycar Station [Shift+F] before dispatching!" % [resident_name_for(save, chosen_pilot), str((sky_ops_map[chosen_pilot] as Dictionary).get("name", "Skycar"))]}
		if sky_pax_map.has(chosen_pilot):
			return {"ok": false, "reason": "%s is currently riding inside a Skycar cabin — wait until disembarked!" % resident_name_for(save, chosen_pilot)}
		if pioneers_map.has(chosen_pilot):
			return {"ok": false, "reason": "%s is stationed on a Frontier Hold — cannot fly First Light AI routes!" % resident_name_for(save, chosen_pilot)}
	else:
		var free_ps := free_pilot_ids(save)
		if free_ps.is_empty():
			return {"ok": false, "reason": "All hired crew are busy flying or servicing — recruit another resident or wait for relief!"}
		chosen_pilot = free_ps[0]

	var abandon_note := ""
	if visitors != null and visitors.has_method("crew_abandon_warning"):
		abandon_note = str(visitors.crew_abandon_warning(chosen_pilot, save, bay_builder))

	# Finite outbound & destination stock check + atomic debit
	var debit := _check_and_debit_leg_inputs(rspec, craft_id, save, hubs, min_home_stock, max_buy_price, min_margin)
	if not bool(debit.get("ok", false)):
		return debit

	# If player was currently selected on craft_id, seamlessly move player's active slip to the next idle hull!
	if str(save.craft_id) == craft_id:
		for other_c in idle_hulls:
			if other_c != craft_id:
				save.craft_id = other_c
				(save.hull_states[other_c] as Dictionary)["berth_id"] = "first_light_slip"
				break

	# Remove any old paused/relieved entry for this craft_id so one clean slot exists per hull
	for i in range(save.supply_routes.size() - 1, -1, -1):
		if str((save.supply_routes[i] as Dictionary).get("craft_id", "")) == craft_id:
			save.supply_routes.remove_at(i)

	var leg_op := "flt_%s_%s_%d" % [craft_id, hub_id, save.next_lot_id]
	save.next_lot_id += 1
	var route_rec := {
		"id": "sr_%s" % craft_id,
		"craft_id": craft_id,
		"hub_id": hub_id,
		"origin_id": str(rspec["origin_id"]),
		"route_kind": str(rspec["route_kind"]),
		"pilot_id": chosen_pilot,
		"relief_pilot_id": "",
		"stage": "assigned",
		"progress": 0.0,
		"stage_t": 0.0,
		"outbound_cargo": (debit["outbound_cargo"] as Dictionary).duplicate(),
		"return_cargo": {},
		"reserved_scrip": int(debit["reserved_scrip"]),
		"fuel_paid": true,
		"used_drum": bool(debit["used_drum"]),
		"fuel_cash": int(debit["fuel_cash"]),
		"aborted": false,
		"pilot_share": int(debit["pilot_share"]),
		"express_window_s": float(rspec.get("express_window_s", 0.0)),
		"elapsed_s": 0.0,
		"divert_hub_id": "",
		"standing": standing,
		"min_home_stock": min_home_stock,
		"max_buy_price": max_buy_price,
		"min_margin": min_margin,
		"pause_reason": "",
		"leg_op_id": leg_op,
		"settled_hub": false,
		"settled_home": false,
		"saw_player_wake": false,
		"created_clock": maxf(0.0, clock),
	}
	save.supply_routes.append(route_rec)
	(save.hull_states[craft_id] as Dictionary)["berth_id"] = "in_flight"
	(save.hull_states[craft_id] as Dictionary)["last_pilot_id"] = chosen_pilot

	if not save.chapters.has("two_wakes"):
		save.chapters["two_wakes"] = {"state": "active", "method": "", "commissioned_clock": 0.0}
	elif str((save.chapters["two_wakes"] as Dictionary).get("state", "unseen")) == "unseen":
		(save.chapters["two_wakes"] as Dictionary)["state"] = "active"

	# Immediately drop pilot from any wharf crane/rigging station on dispatch frame!
	if visitors != null and visitors.has_method("sync_residents"):
		for cn in visitors._crew_nodes:
			if str(cn.get("id", "")) == chosen_pilot:
				cn["stationed"] = false
				cn["station_piece_id"] = ""
				cn["state"] = "FLYING_ROUTE"
				cn["task"] = "Flying %s -> %s" % [str(sp_c["name"]), str(rspec["name"])]
				var rn: Node3D = cn.get("node") as Node3D
				if rn != null and is_instance_valid(rn):
					rn.visible = false

	rebuild_from_save(save, bay_builder)
	var p_name := resident_name_for(save, chosen_pilot)
	var fuel_txt := "1 Fuel Drum" if bool(debit["used_drum"]) else "%d scrip fuel" % int(debit["fuel_cash"])
	var note_s := (" (%s)" % abandon_note) if not abandon_note.is_empty() else ""
	var msg := "Dispatched %s in %s -> %s [%s · share %ds]%s" % [p_name, str(sp_c["name"]), str(rspec["name"]), fuel_txt, int(debit["pilot_share"]), note_s]
	event_log.append({"clock": clock, "event": "dispatch", "craft_id": craft_id, "hub_id": hub_id, "pilot_id": chosen_pilot, "op_id": leg_op})
	return {"ok": true, "msg": msg, "abandon_note": abandon_note, "op_id": leg_op}

func divert_route(craft_id: String, new_hub_id: String, save, bay_builder) -> Dictionary:
	## Diverts an outbound/holding aircraft safely to another hub or back to First Light ("first_light")
	## preserving all outbound cargo & reserved scrip!
	var rt := active_route_for_craft(save, craft_id)
	if rt.is_empty():
		return {"ok": false, "reason": "%s has no active flight to divert" % str(spec_for(craft_id)["name"])}
	var st := str(rt.get("stage", ""))
	if not st in ["assigned", "loading", "outbound", "holding"]:
		return {"ok": false, "reason": "%s is already %s — too late to divert outbound leg" % [str(spec_for(craft_id)["name"]), st]}
	if new_hub_id == "first_light":
		# Safe abort return home: move outbound cargo straight into return_cargo so it unloads cleanly at home!
		var out_c: Dictionary = (rt.get("outbound_cargo", {}) as Dictionary).duplicate()
		var ret_c: Dictionary = (rt.get("return_cargo", {}) as Dictionary).duplicate()
		for k in out_c:
			ret_c[k] = int(ret_c.get(k, 0)) + int(out_c[k])
		rt["outbound_cargo"] = {}
		rt["return_cargo"] = ret_c
		rt["divert_hub_id"] = "first_light"
		rt["aborted"] = true
		rt["settled_hub"] = true
		rt["standing"] = false
		rt["stage"] = "returning"
		rt["progress"] = maxf(0.58, 1.0 - float(rt.get("progress", 0.25)))
		rebuild_from_save(save, bay_builder)
		event_log.append({"clock": float(save.clock), "event": "divert_home", "craft_id": craft_id, "op_id": str(rt.get("leg_op_id", ""))})
		return {"ok": true, "msg": "Diverted %s safely back to First Light Bay with full cargo intact!" % str(spec_for(craft_id)["name"])}
	var new_spec := route_spec_for(new_hub_id)
	if new_spec.is_empty():
		return {"ok": false, "reason": "Unknown diversion destination: %s" % new_hub_id}
	if str(new_spec["route_kind"]) == "crown_strip":
		var sp_div := spec_for(craft_id)
		if not bool(sp_div.get("crown_strip_ok", false)):
			return {"ok": false, "reason": "%s cannot divert onto short Crown Strips!" % str(sp_div["name"])}
		var khs_d: Dictionary = save.hub_states.get("kiln", {}) as Dictionary
		var whs_d: Dictionary = save.hub_states.get("wrens", {}) as Dictionary
		if not bool(khs_d.get("crown_lift_walked", false)) or not bool(whs_d.get("crown_walked", false)):
			return {"ok": false, "reason": "Walk both Wren's & Kiln Crown lifts before diverting onto Crown Strip Express!"}
	rt["divert_hub_id"] = new_hub_id
	rt["hub_id"] = new_hub_id
	rt["route_kind"] = str(new_spec["route_kind"])
	rt["origin_id"] = str(new_spec["origin_id"])
	rt["stage"] = "diverted"
	rebuild_from_save(save, bay_builder)
	event_log.append({"clock": float(save.clock), "event": "divert_hub", "craft_id": craft_id, "to": new_hub_id, "op_id": str(rt.get("leg_op_id", ""))})
	return {"ok": true, "msg": "Diverted %s -> %s (manifest preserved)!" % [str(spec_for(craft_id)["name"]), str(new_spec["name"])]}

func relieve_pilot(craft_id: String, new_pilot_id: String, save, bay_builder, visitors = null) -> Dictionary:
	## Relieves a pilot: if new_pilot_id is non-empty and free, swaps them onto the flight;
	## otherwise recalls/pauses a standing route once relieved or immediately if paused/assigned.
	ensure_hull_states(save)
	var rt := active_route_for_craft(save, craft_id)
	if rt.is_empty():
		return {"ok": false, "reason": "%s has no active pilot to relieve" % str(spec_for(craft_id)["name"])}
	var old_pid := str(rt.get("pilot_id", ""))
	if not new_pilot_id.is_empty():
		if new_pilot_id == old_pid:
			return {"ok": false, "reason": "%s is already flying %s" % [resident_name_for(save, old_pid), str(spec_for(craft_id)["name"])]}
		var found_np := false
		for rr in save.residents:
			if str((rr as Dictionary).get("id", "")) == new_pilot_id:
				found_np = true
				break
		if not found_np:
			return {"ok": false, "reason": "Unknown relief pilot: %s" % new_pilot_id}
		var flying := BayVisitors.active_flight_pilot_ids(save)
		if flying.has(new_pilot_id):
			return {"ok": false, "reason": "%s is busy flying another aircraft!" % resident_name_for(save, new_pilot_id)}
		var maint := BayVisitors.active_maint_crew_ids(save)
		if maint.has(new_pilot_id):
			return {"ok": false, "reason": "%s is servicing %s on the Hangar Maintenance Trestle!" % [resident_name_for(save, new_pilot_id), str(maint[new_pilot_id]).capitalize()]}
		var sky_ops_r := BayVisitors.active_skycar_operator_ids(save)
		if sky_ops_r.has(new_pilot_id):
			return {"ok": false, "reason": "%s is operating %s — relieve them before assigning as relief pilot!" % [resident_name_for(save, new_pilot_id), str((sky_ops_r[new_pilot_id] as Dictionary).get("name", "Skycar"))]}
		var sky_pax_r := BayVisitors.active_skycar_passenger_ids(save)
		if sky_pax_r.has(new_pilot_id):
			return {"ok": false, "reason": "%s is riding a Skycar cabin — wait until disembarked!" % resident_name_for(save, new_pilot_id)}
		var pioneers_r := BayVisitors.active_pioneer_crew_ids(save)
		if pioneers_r.has(new_pilot_id):
			return {"ok": false, "reason": "%s is stationed on a Frontier Hold — cannot assign as inner-Bay relief pilot!" % resident_name_for(save, new_pilot_id)}
		rt["relief_pilot_id"] = new_pilot_id
		rt["pilot_id"] = new_pilot_id
		(save.hull_states[craft_id] as Dictionary)["last_pilot_id"] = new_pilot_id
		if visitors != null:
			visitors.sync_residents(save, bay_builder)
		rebuild_from_save(save, bay_builder)
		event_log.append({"clock": float(save.clock), "event": "relieve_swap", "craft_id": craft_id, "old_pilot": old_pid, "new_pilot": new_pilot_id})
		return {"ok": true, "msg": "Relieved %s — %s now piloting %s!" % [resident_name_for(save, old_pid), resident_name_for(save, new_pilot_id), str(spec_for(craft_id)["name"])]}
	# Stand down standing repeats so pilot is relieved on return (or immediately if still assigned/loading)
	rt["standing"] = false
	if str(rt.get("stage", "")) in ["assigned", "loading"]:
		var out_c: Dictionary = rt.get("outbound_cargo", {})
		for k in out_c:
			save.resources[k] = mini(99999, int(save.resources.get(k, 0)) + int(out_c[k]))
		save.scrip += int(rt.get("reserved_scrip", 0))
		if bool(rt.get("used_drum", false)):
			save.fuel_drums = mini(999, int(save.fuel_drums) + 1)
		elif int(rt.get("fuel_cash", 0)) > 0:
			save.scrip += int(rt.get("fuel_cash", 0))
		rt["outbound_cargo"] = {}
		rt["reserved_scrip"] = 0
		rt["used_drum"] = false
		rt["fuel_cash"] = 0
		rt["stage"] = "relieved"
		rt["pause_reason"] = "Pilot relieved at slip (fuel & cargo refunded)"
		(save.hull_states[craft_id] as Dictionary)["berth_id"] = "first_light_berth2"
		if visitors != null:
			visitors.sync_residents(save, bay_builder)
		rebuild_from_save(save, bay_builder)
		event_log.append({"clock": float(save.clock), "event": "relieve_immediate", "craft_id": craft_id, "pilot": old_pid})
		return {"ok": true, "msg": "Relieved %s at slip; cargo, scrip & fuel returned to yard!" % resident_name_for(save, old_pid)}
	event_log.append({"clock": float(save.clock), "event": "relieve_scheduled", "craft_id": craft_id, "pilot": old_pid})
	return {"ok": true, "msg": "%s will stand down and be relieved on return to First Light!" % resident_name_for(save, old_pid)}

func takeover_route(craft_id: String, save, sim, bay_builder, visitors = null) -> Dictionary:
	## Seamlessly hands manual control of an in-flight/berthed AI aircraft to the player
	## at its exact world position with its exact physical manifest (zero duplication/loss!).
	if save == null or sim == null:
		return {"ok": false, "reason": "No active flight simulation"}
	if save.has_vehicle_cargo("craft"):
		return {"ok": false, "reason": "Unload your current aircraft cargo before taking over %s!" % str(spec_for(craft_id)["name"])}
	var rt := active_route_for_craft(save, craft_id)
	if rt.is_empty():
		return {"ok": false, "reason": "%s is not currently out on a flight" % str(spec_for(craft_id)["name"])}
	var world_pos := _sample_route_pos(rt)
	var old_pilot := str(rt.get("pilot_id", ""))
	var old_craft := str(save.craft_id)
	ensure_hull_states(save)
	if old_craft != craft_id and save.hull_states.has(old_craft):
		(save.hull_states[old_craft] as Dictionary)["berth_id"] = "first_light_berth2"

	# Transfer physical manifest aboard the taken-over aircraft into player's vehicle_cargo["craft"]!
	var aboard_items: Dictionary = {}
	var out_c: Dictionary = rt.get("outbound_cargo", {})
	var ret_c: Dictionary = rt.get("return_cargo", {})
	for k in out_c:
		if int(out_c[k]) > 0:
			aboard_items[str(k)] = int(aboard_items.get(str(k), 0)) + int(out_c[k])
	for k in ret_c:
		if int(ret_c[k]) > 0:
			aboard_items[str(k)] = int(aboard_items.get(str(k), 0)) + int(ret_c[k])
	var refund_sc := int(rt.get("reserved_scrip", 0))
	if refund_sc > 0:
		save.scrip += refund_sc
	if not aboard_items.is_empty():
		var inb_hub := str(rt.get("hub_id", "")) if not ret_c.is_empty() else ""
		if inb_hub == "crown_express":
			inb_hub = "kiln"
		save.vehicle_cargo["craft"] = {
			"lot_id": save.alloc_lot_id(),
			"origin": "first_light" if inb_hub.is_empty() else inb_hub,
			"inbound_hub": inb_hub,
			"inbound_items": aboard_items.duplicate() if not inb_hub.is_empty() else {},
			"mark": "",
			"items": aboard_items,
		}
		save.sync_regional_mirror()

	# Remove AI route & relieve AI pilot cleanly back to First Light
	for i in range(save.supply_routes.size() - 1, -1, -1):
		if str((save.supply_routes[i] as Dictionary).get("craft_id", "")) == craft_id:
			save.supply_routes.remove_at(i)
	save.craft_id = craft_id
	(save.hull_states[craft_id] as Dictionary)["berth_id"] = "first_light_slip"

	# Place player cleanly in the cockpit at the AI aircraft's exact position & heading (on_deck if berthed on Crown Strip!)
	var rspec_tk := route_spec_for(str(rt.get("hub_id", "wrens")))
	var wps_tk: Array = rspec_tk.get("waypoints", [])
	var prog_tk := clampf(float(rt.get("progress", 0.0)), 0.0, 1.0)
	var hvec_tk := Vector3(0.0, 0.0, -1.0)
	if prog_tk >= 0.10 and prog_tk <= 0.48:
		hvec_tk = _sample_polyline_dir(wps_tk, (prog_tk - 0.10) / 0.38, true)
	elif prog_tk >= 0.56 and prog_tk <= 0.96:
		hvec_tk = _sample_polyline_dir(wps_tk, (prog_tk - 0.56) / 0.40, false)
	var berthed_crown := str(rt.get("hub_id", "")) == "crown_express" and str(rt.get("stage", "")) in ["berthed", "accepted"]
	sim.apply_tuning(tuning_for(craft_id))
	if berthed_crown:
		sim.pos = Vector3(KilnLayout.CROWN_STRIP_CENTER.x, KilnLayout.CROWN_Y + 1.05, KilnLayout.CROWN_STRIP_CENTER.z)
		sim.yaw = PI * 0.5
		sim.wet = false
		sim.on_deck = true
		sim.speed = 0.0
		sim.throttle = 0.0
		sim.has_flown = false
	else:
		sim.pos = Vector3(world_pos.x, maxf(world_pos.y, 1.2), world_pos.z)
		sim.yaw = atan2(hvec_tk.x, -hvec_tk.z) if hvec_tk.length_squared() > 0.01 else 0.0
		sim.wet = (sim.pos.y <= 3.0)
		sim.on_deck = false
		sim.speed = 0.0 if sim.wet else 44.0
		sim.throttle = 0.0 if sim.wet else 0.72
		sim.has_flown = not sim.wet
	sim.vs = 0.0
	sim.pitch = 0.0
	sim.roll = 0.0

	if visitors != null:
		visitors.sync_residents(save, bay_builder)
	rebuild_from_save(save, bay_builder)
	event_log.append({"clock": float(save.clock), "event": "takeover", "craft_id": craft_id, "relieved_pilot": old_pilot, "pos": [sim.pos.x, sim.pos.y, sim.pos.z]})
	return {"ok": true, "craft_id": craft_id, "msg": "Took over %s from %s with manifest intact (refunded %ds reserve)!" % [str(spec_for(craft_id)["name"]), resident_name_for(save, old_pilot), refund_sc]}

func service_hull(craft_id: String, save, bay_builder, visitors = null) -> Dictionary:
	## Performs visible Hangar Maintenance on a worn hull: spends 1 Fitting + mechanic check -> resets rotations!
	if save == null or bay_builder == null:
		return {"ok": false, "reason": "No save"}
	if bay_builder.count_with_tag("hangar") < 1:
		return {"ok": false, "reason": "Build Twin Seaplane Hangar first"}
	if not craft_id in save.owned_craft:
		return {"ok": false, "reason": "Hull not owned"}
	ensure_hull_states(save)
	if is_craft_ai_locked(save, craft_id):
		return {"ok": false, "reason": "%s is out flying — wait for return before servicing!" % str(spec_for(craft_id)["name"])}
	var hs: Dictionary = hull_state(save, craft_id)
	if bool(hs.get("in_maintenance", false)):
		return {"ok": false, "reason": "%s is already on the maintenance trestle (%.0fs left)" % [str(spec_for(craft_id)["name"]), float(hs.get("maint_left_s", 0.0))]}
	if int(hs.get("rotations", 0)) == 0 and not bool(hs.get("service_due", false)):
		return {"ok": false, "reason": "%s is already freshly serviced (0/%d rotations)" % [str(spec_for(craft_id)["name"]), SERVICE_DUE_ROTATIONS]}
	if int(save.resources.get("fittings", 0)) < 1:
		return {"ok": false, "reason": "Need 1 Brass Fitting to service %s in Hangar" % str(spec_for(craft_id)["name"])}
	# Require at least 1 free grounded crew member when crew exist, and reserve them on the trestle!
	var free_ps := free_pilot_ids(save)
	if not save.residents.is_empty() and free_ps.is_empty():
		return {"ok": false, "reason": "All crew are away flying or servicing — wait for a mechanic/hand to return before starting hangar service!"}
	# NEVER leave player without a playable idle hull (even when owning only 1 aircraft!)
	var idle_h := idle_playable_hulls(save)
	if idle_h.size() <= 1:
		return {"ok": false, "reason": "Cannot put your only free hull into hangar maintenance — keep at least 1 flyable boat at slip!"}
	save.resources["fittings"] = int(save.resources["fittings"]) - 1
	hs["in_maintenance"] = true
	hs["maint_left_s"] = MAINT_DURATION_S
	hs["berth_id"] = "hangar_bay"
	hs["maint_crew_id"] = free_ps[0] if not free_ps.is_empty() else ""
	var chosen_mech := str(hs["maint_crew_id"])
	if craft_id == str(save.craft_id):
		for other_c in idle_h:
			if other_c != craft_id:
				save.craft_id = other_c
				(save.hull_states[other_c] as Dictionary)["berth_id"] = "first_light_slip"
				break
	# Immediately un-station the reserved mechanic from any crane/wharf duty on the service start frame!
	if not chosen_mech.is_empty() and visitors != null and visitors.get("_crew_nodes") is Array:
		for cn in visitors._crew_nodes:
			if str(cn.get("id", "")) == chosen_mech:
				cn["stationed"] = false
				cn["station_piece_id"] = ""
				cn["state"] = "MAINT_SERVICE"
				cn["task"] = "Servicing %s on Maintenance Trestle" % str(spec_for(craft_id)["name"])
				break
	rebuild_from_save(save, bay_builder)
	event_log.append({"clock": float(save.clock), "event": "maint_start", "craft_id": craft_id, "crew_id": chosen_mech})
	return {"ok": true, "msg": "Hauled %s onto Hangar Maintenance Trestle (-1 Fitting · %.0fs full check)!" % [str(spec_for(craft_id)["name"]), MAINT_DURATION_S]}

func _sample_route_pos(rt: Dictionary) -> Vector3:
	var hid := str(rt.get("hub_id", "wrens"))
	var spec := route_spec_for(hid)
	var wps: Array = spec.get("waypoints", [FirstLightBay.CENTER + Vector3(-12.0, 2.0, -16.0), Vector3(96.0, 2.0, -318.0)])
	var p := clampf(float(rt.get("progress", 0.0)), 0.0, 1.0)
	if p <= 0.10:
		return wps[0] as Vector3
	elif p <= 0.48:
		var t := (p - 0.10) / 0.38
		return _sample_polyline(wps, t)
	elif p <= 0.56:
		return wps[wps.size() - 1] as Vector3
	elif p <= 0.96:
		var t := (p - 0.56) / 0.40
		return _sample_polyline(wps, 1.0 - t)
	return wps[0] as Vector3

static func _sample_polyline(wps: Array, t_in: float) -> Vector3:
	if wps.is_empty():
		return FirstLightBay.CENTER
	if wps.size() == 1:
		return wps[0] as Vector3
	var t := clampf(t_in, 0.0, 1.0)
	var total := 0.0
	var segs: Array[float] = []
	for i in range(wps.size() - 1):
		var d := (wps[i] as Vector3).distance_to(wps[i + 1] as Vector3)
		segs.append(d)
		total += d
	if total <= 0.01:
		return wps[0] as Vector3
	var target_d := t * total
	var acc := 0.0
	for i in segs.size():
		var sl := segs[i]
		if acc + sl >= target_d or i == segs.size() - 1:
			var frac := clampf((target_d - acc) / maxf(sl, 0.001), 0.0, 1.0)
			return (wps[i] as Vector3).lerp(wps[i + 1] as Vector3, frac)
		acc += sl
	return wps[wps.size() - 1] as Vector3

static func _sample_polyline_dir(wps: Array, t_in: float, forward := true) -> Vector3:
	var t0 := clampf(t_in - 0.015, 0.0, 1.0)
	var t1 := clampf(t_in + 0.015, 0.0, 1.0)
	var a := _sample_polyline(wps, t0 if forward else (1.0 - t0))
	var b := _sample_polyline(wps, t1 if forward else (1.0 - t1))
	var d := b - a
	return d.normalized() if d.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)

func rebuild_from_save(save, bay_builder) -> void:
	if _parked_root != null:
		for c in _parked_root.get_children(): c.queue_free()
	if _ai_root != null:
		for c in _ai_root.get_children(): c.queue_free()
	parked_nodes.clear()
	ai_pilots.clear()
	if save == null:
		return
	ensure_hull_states(save)

	# Position Hangar Maintenance Trestle & Fleet Dispatch Chart Stand cleanly beside First Light's Twin Seaplane Hangar!
	var hangars: Array = bay_builder.pieces_with_tag("hangar") if bay_builder != null else []
	var has_hangar: bool = not hangars.is_empty()
	if second_berth_root != null:
		second_berth_root.visible = has_hangar
	if hangar_props_root != null:
		hangar_props_root.visible = has_hangar
		if has_hangar:
			var hp: Vector3 = (hangars[0] as Dictionary)["pos"]
			hangar_props_root.position = hp
			hangar_props_root.rotation.y = -float((hangars[0] as Dictionary).get("yaw", 0.0))

	var busy_craft := {}
	busy_craft[str(save.craft_id)] = true
	for r_raw in save.supply_routes:
		if not r_raw is Dictionary:
			continue
		var r: Dictionary = r_raw
		var st := str(r.get("stage", "outbound"))
		if st in ["paused", "relieved"]:
			continue
		var cid := str(r["craft_id"])
		busy_craft[cid] = true
		var hid := str(r["hub_id"])
		var rspec := route_spec_for(hid)
		if rspec.is_empty():
			rspec = ROUTES[1]
		var props: Array[Node3D] = []
		var node := load_craft_model(cid, props)
		# Add diegetic callsign & stage badge on flying AI aircraft!
		var tag := WorldSign.new()
		tag.name = "FlightCallsign"
		tag.font_size = 28
		tag.pixel_size = 0.012
		tag.outline_size = 7
		tag.outline_modulate = Color("#12191c")
		tag.modulate = Color("#ffe394")
		tag.position = Vector3(0.0, 4.6, 0.0)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.text = "%s · %s" % [str(spec_for(cid)["name"]).to_upper(), resident_name_for(save, str(r.get("pilot_id", "")))]
		node.add_child(tag)
		node.position = _sample_route_pos(r)
		var p_init := clampf(float(r.get("progress", 0.0)), 0.0, 1.0)
		var wps_init: Array = rspec["waypoints"]
		var hv_init := _sample_polyline_dir(wps_init, (p_init - 0.10) / 0.38, true) if (p_init >= 0.10 and p_init <= 0.48) else (_sample_polyline_dir(wps_init, (p_init - 0.56) / 0.40, false) if (p_init >= 0.56 and p_init <= 0.96) else Vector3(0.0, 0.0, -1.0))
		if hv_init.length_squared() > 0.01:
			node.rotation.y = atan2(-hv_init.x, -hv_init.z)
		node.visible = (visibility_mode != "distant")
		_ai_root.add_child(node)
		if _npr != null:
			_npr.convert_subtree(node)
		var sp_craft: Dictionary = spec_for(cid)
		ai_pilots.append({
			"id": str(r.get("id", cid)),
			"craft_id": cid,
			"hub_id": hid,
			"hub_name": str(rspec["name"]),
			"dest": rspec["dest"],
			"waypoints": rspec["waypoints"],
			"base_flight_s": float(rspec["base_flight_s"]),
			"yield": (rspec["yield"] as Dictionary).duplicate(),
			"speed_mult": float(sp_craft.get("ai_speed_mult", 1.0)),
			"yield_mult": int(sp_craft.get("ai_yield_mult", 1)),
			"progress": float(r.get("progress", 0.0)),
			"node": node,
			"tag": tag,
			"props": props,
			"save_ref": r,
		})

	# Render parked spare hulls at Second Overnight Berth (or up on Hangar Maintenance Trestle if in_maintenance!)
	var park_idx := 0
	for cid_v in save.owned_craft:
		var cid := str(cid_v)
		var hs_c := hull_state(save, cid)
		if bool(hs_c.get("in_maintenance", false)) and has_hangar:
			var props_m: Array[Node3D] = []
			var mm := load_craft_model(cid, props_m)
			var h_rot := -float((hangars[0] as Dictionary).get("yaw", 0.0))
			var h_pos: Vector3 = (hangars[0] as Dictionary)["pos"]
			mm.position = h_pos + Vector3(-7.6, 1.05, 0.6).rotated(Vector3.UP, h_rot)
			mm.scale = Vector3.ONE * 0.56
			mm.rotation.y = h_rot + 0.10
			_parked_root.add_child(mm)
			if _npr != null:
				_npr.convert_subtree(mm)
			parked_nodes.append(mm)
			continue
		if busy_craft.has(cid):
			continue
		var props_p: Array[Node3D] = []
		var m := load_craft_model(cid, props_p)
		m.position = second_berth_pos + Vector3(float(park_idx) * 14.0, 0.0, float(park_idx) * 8.0)
		m.rotation.y = 0.22
		_parked_root.add_child(m)
		if _npr != null:
			_npr.convert_subtree(m)
		parked_nodes.append(m)
		park_idx += 1

func _execute_hub_exchange(rt: Dictionary, save, hubs, clock: float) -> void:
	## Atomic idempotent hub arrival exchange: consumes finite destination stock & records real receipts!
	var leg_op := str(rt.get("leg_op_id", ""))
	var hub_op := leg_op + ":hub"
	if bool(rt.get("settled_hub", false)) or (not leg_op.is_empty() and save.completed_ops.has(hub_op)):
		rt["settled_hub"] = true
		return
	var hid := str(rt.get("hub_id", "wrens"))
	var rspec := route_spec_for(hid)
	var actual_hub := "kiln" if hid == "crown_express" else hid
	var hs: Dictionary = NeighbourHubs.ensure_hub_state(save, actual_hub)
	var cid := str(rt.get("craft_id", "albatross"))
	var sp_c := spec_for(cid)
	var out_c: Dictionary = (rt.get("outbound_cargo", {}) as Dictionary).duplicate()
	var ret_c: Dictionary = (rt.get("return_cargo", {}) as Dictionary).duplicate()
	var res_sc := int(rt.get("reserved_scrip", 0))
	var sold_gross := 0

	if hid == "jacks":
		var lots_wanted := int(out_c.get("rope", 0))
		var avail := int(hs.get("timber_lots", 1)) if not hs.is_empty() else lots_wanted
		var take_lots := mini(lots_wanted, avail)
		if take_lots > 0:
			if not hs.is_empty():
				hs["timber_lots"] = maxi(0, avail - take_lots)
				hs["visits"] = int(hs.get("visits", 0)) + 1
			out_c["rope"] = maxi(0, int(out_c.get("rope", 0)) - take_lots)
			if int(out_c["rope"]) <= 0:
				out_c.erase("rope")
			ret_c["driftwood"] = int(ret_c.get("driftwood", 0)) + take_lots * 4
		# Return any unused rope safely aboard
		for k in out_c:
			if int(out_c[k]) > 0:
				ret_c[k] = int(ret_c.get(k, 0)) + int(out_c[k])
		out_c.clear()
	elif hid == "wrens":
		var lots_wanted := int(out_c.get("planks", 0)) / 2
		var avail := int(hs.get("silk_lots", 2)) if not hs.is_empty() else lots_wanted
		var take_lots := mini(lots_wanted, avail)
		if take_lots > 0:
			if not hs.is_empty():
				hs["silk_lots"] = maxi(0, avail - take_lots)
				hs["visits"] = int(hs.get("visits", 0)) + 1
			out_c["planks"] = maxi(0, int(out_c.get("planks", 0)) - take_lots * 2)
			if int(out_c["planks"]) <= 0:
				out_c.erase("planks")
			ret_c["caldera_silk"] = int(ret_c.get("caldera_silk", 0)) + take_lots * 2
		for k in out_c:
			if int(out_c[k]) > 0:
				ret_c[k] = int(ret_c.get(k, 0)) + int(out_c[k])
		out_c.clear()
	elif hid == "kiln":
		var lots_wanted := res_sc / NeighbourHubs.KILN_ORE_LOT_PRICE
		var avail_bins := int(hs.get("ore_bins", 2)) if not hs.is_empty() else (lots_wanted * 2)
		var take_lots := mini(lots_wanted, avail_bins / 2)
		if take_lots > 0:
			if not hs.is_empty():
				hs["ore_bins"] = maxi(0, avail_bins - take_lots * 2)
				hs["visits"] = int(hs.get("visits", 0)) + 1
			res_sc -= take_lots * NeighbourHubs.KILN_ORE_LOT_PRICE
			ret_c["volcanic_ore"] = int(ret_c.get("volcanic_ore", 0)) + take_lots * 2
		# Express timed delivery bonus ONLY when actual cargo was traded (qty > 0, strictly funded from Kiln's bounded budget!)
		var exp_win := float(rt.get("express_window_s", 0.0))
		if take_lots > 0 and bool(sp_c.get("express_capable", false)) and exp_win > 0.0 and float(rt.get("elapsed_s", 999.0)) <= exp_win * 0.62 and not hs.is_empty():
			var b_avail := int(hs.get("budget", 0))
			var bonus := mini(EXPRESS_BONUS_SCRIP, b_avail)
			if bonus > 0:
				hs["budget"] = b_avail - bonus
				save.scrip += bonus
				save.trade_income += bonus
				sold_gross += bonus
				save.record_receipt("kiln", "Kiln Express Dispatch", {"volcanic_ore": take_lots * 2}, bonus, clock, hub_op + ":exp")
	elif hid == "crown_express":
		# Crown Strip Express delivers parts (2 Scrap + 1 Fitting) into Kiln's finite open_orders/budget;
		# if accepted AND Kiln has >= 2 ore_bins, buys 2 Volcanic Ore for 12 scrip out of proceeds (NEVER free ore!).
		var sold_parts := false
		var has_parts := int(out_c.get("scrap", 0)) >= 2 and int(out_c.get("fittings", 0)) >= 1
		if has_parts and not hs.is_empty() and int(hs.get("open_orders", 0)) >= 1:
			var quote := NeighbourHubs.stock_curve_price(NeighbourHubs.KILN_BASE_PARTS_PRICE, NeighbourHubs.KILN_TARGET_STOCK, int(hs.get("stock_pos", 2)))
			var b_avail := int(hs.get("budget", 0))
			var pay := mini(quote, b_avail)
			if pay > 0:
				sold_parts = true
				out_c["scrap"] = int(out_c["scrap"]) - 2
				out_c["fittings"] = int(out_c["fittings"]) - 1
				if int(out_c["scrap"]) <= 0: out_c.erase("scrap")
				if int(out_c["fittings"]) <= 0: out_c.erase("fittings")
				hs["budget"] = b_avail - pay
				hs["open_orders"] = maxi(0, int(hs.get("open_orders", 1)) - 1)
				hs["stock_pos"] = mini(12, int(hs.get("stock_pos", 2)) + 1)
				hs["deliveries"] = int(hs.get("deliveries", 0)) + 1
				save.scrip += pay
				save.trade_income += pay
				sold_gross += pay
				save.record_receipt("kiln", "Ada (Kiln Crown Strip)", {"scrap": 2, "fittings": 1}, pay, clock, hub_op + ":parts")
				var avail_bins := int(hs.get("ore_bins", 0))
				if avail_bins >= 2 and int(save.scrip) >= NeighbourHubs.KILN_ORE_LOT_PRICE:
					save.scrip -= NeighbourHubs.KILN_ORE_LOT_PRICE
					hs["ore_bins"] = maxi(0, avail_bins - 2)
					hs["visits"] = int(hs.get("visits", 0)) + 1
					ret_c["volcanic_ore"] = int(ret_c.get("volcanic_ore", 0)) + 2
		var exp_win := float(rt.get("express_window_s", 0.0))
		if sold_parts and bool(sp_c.get("express_capable", false)) and exp_win > 0.0 and float(rt.get("elapsed_s", 999.0)) <= exp_win * 0.62 and not hs.is_empty():
			var b_avail2 := int(hs.get("budget", 0))
			var bonus2 := mini(EXPRESS_BONUS_SCRIP, b_avail2)
			if bonus2 > 0:
				hs["budget"] = b_avail2 - bonus2
				save.scrip += bonus2
				save.trade_income += bonus2
				sold_gross += bonus2
				save.record_receipt("kiln", "Kiln Crown Express Window", {"fittings": 1}, bonus2, clock, hub_op + ":exp")
		for k in out_c:
			if int(out_c[k]) > 0:
				ret_c[k] = int(ret_c.get(k, 0)) + int(out_c[k])
		out_c.clear()

	rt["outbound_cargo"] = out_c
	rt["return_cargo"] = ret_c
	rt["reserved_scrip"] = res_sc
	rt["settled_hub"] = true
	if sold_gross > 0 or not ret_c.is_empty():
		var g_hid := "kiln" if hid == "crown_express" else hid
		BayArchipelagoGrowth.record_freight(save, g_hid, 2)
		BayArchipelagoGrowth.record_freight(save, "first_light", 1)
	if not leg_op.is_empty():
		save.record_completed_op(hub_op, {"ok": true, "gross": sold_gross, "return_cargo": ret_c.duplicate()})
	event_log.append({"clock": snappedf(clock, 0.01), "event": "hub_accepted", "craft_id": cid, "hub_id": hid, "return_cargo": ret_c.duplicate(), "gross": sold_gross, "op_id": hub_op})

func _execute_home_settlement(rt: Dictionary, save, logistics, hubs, bay_builder, visitors, clock: float) -> void:
	## Atomic idempotent arrival deposit, rotation wear, pilot relief, chapter check & standing re-dispatch!
	var leg_op := str(rt.get("leg_op_id", ""))
	var home_op := leg_op + ":home"
	var cid := str(rt.get("craft_id", "albatross"))
	if bool(rt.get("settled_home", false)) or (not leg_op.is_empty() and save.completed_ops.has(home_op)):
		rt["settled_home"] = true
		return
	var ret_c: Dictionary = (rt.get("return_cargo", {}) as Dictionary).duplicate()
	var is_aborted := bool(rt.get("aborted", false)) or str(rt.get("divert_hub_id", "")) == "first_light"
	# Full home-dock backpressure (SPRINTS.md:29): NEVER clamp or drop excess cargo — hold ENTIRE consignment aboard!
	if not is_aborted and not ret_c.is_empty() and bay_builder != null:
		var home_cap: int = NeighbourHubs.home_storage_cap(bay_builder)
		var cur_total := 0
		for rk in save.resources:
			cur_total += int(save.resources[rk])
		var add_total := 0
		for k in ret_c:
			if k != "fuel_drums" and k != "fish_baskets":
				add_total += int(ret_c[k])
		if cur_total + add_total > home_cap:
			rt["stage"] = "holding"
			rt["progress"] = 0.95
			rt["pause_reason"] = "Home storage full (%d+%d/%d) — holding full consignment aboard!" % [cur_total, add_total, home_cap]
			return
	var refund_sc := int(rt.get("reserved_scrip", 0))
	if refund_sc > 0:
		save.scrip += refund_sc
	var share := 0 if is_aborted else int(rt.get("pilot_share", 0))
	var share_paid := 0
	if share > 0 and not ret_c.is_empty() and int(save.scrip) >= share:
		save.scrip -= share
		share_paid = share

	var got: Array[String] = []
	for k in ret_c:
		var gain := int(ret_c[k])
		if gain <= 0:
			continue
		if k == "fuel_drums":
			save.fuel_drums = mini(999, int(save.fuel_drums) + gain)
		elif k == "fish_baskets":
			save.fish_baskets = mini(64, int(save.fish_baskets) + gain)
		else:
			save.resources[k] = mini(99999, int(save.resources.get(k, 0)) + gain)
		got.append("+%d %s" % [gain, str(k).replace("_", " ").capitalize()])

	if logistics != null and logistics.has_method("sync_stockpiles"):
		logistics.sync_stockpiles(save)

	rt["return_cargo"] = {}
	rt["reserved_scrip"] = 0
	rt["settled_home"] = true
	if not leg_op.is_empty():
		save.record_completed_op(home_op, {"ok": true, "aborted": is_aborted, "delivered": ret_c.duplicate(), "share_paid": share_paid})

	ensure_hull_states(save)
	var hst: Dictionary = hull_state(save, cid)
	var sp_name := str(spec_for(cid)["name"])
	var hid := str(rt.get("hub_id", "wrens"))
	var rspec := route_spec_for(hid)
	var hname := str(rspec.get("name", hid.capitalize()))
	var p_name := resident_name_for(save, str(rt.get("pilot_id", "")))
	hst["berth_id"] = "first_light_berth2"
	if is_aborted:
		last_delivery_msg = "%s aborted and returned %s safely to First Light (%s returned intact)" % [p_name, sp_name, ", ".join(got) if not got.is_empty() else "empty"]
		event_log.append({"clock": snappedf(clock, 0.01), "event": "home_aborted", "craft_id": cid, "hub_id": hid, "returned": ret_c.duplicate(), "op_id": home_op})
		rt["stage"] = "relieved"
		rt["progress"] = 0.0
		rt["pause_reason"] = "Diverted home — cargo returned intact"
		return

	# Hull rotation wear (3 commercial rotations -> service reminder; NEVER disables mid-air!)
	hst["rotations"] = int(hst.get("rotations", 0)) + 1
	if int(hst["rotations"]) >= SERVICE_DUE_ROTATIONS:
		hst["service_due"] = true

	deliveries_total += 1
	var wear_tag := " [SERVICE DUE: 1 Fitting in Hangar]" if bool(hst["service_due"]) else ""
	last_delivery_msg = "%s returned %s from %s (%s · -%ds share)%s" % [p_name, sp_name, hname, ", ".join(got) if not got.is_empty() else "no cargo", share_paid, wear_tag]

	# Sprint 07 chapter "Two wakes": completes on a real commercial return (water_lane or crown_strip)
	var ch_tw: Dictionary = save.chapters.get("two_wakes", {}) as Dictionary
	if str(ch_tw.get("state", "unseen")) != "complete" and not ret_c.is_empty():
		var meth := "crown_strip" if str(rt.get("route_kind", "water")) == "crown_strip" else "water_lane"
		save.chapters["two_wakes"] = {"state": "complete", "method": meth, "commissioned_clock": maxf(0.0, clock)}
		var pid_m := str(rt.get("pilot_id", ""))
		if pid_m.is_empty():
			pid_m = "crew_maren"
		if not save.person_memory.has(pid_m):
			save.person_memory[pid_m] = {}
		(save.person_memory[pid_m] as Dictionary)["two_wakes_method"] = meth

	event_log.append({"clock": snappedf(clock, 0.01), "event": "home_relieved", "craft_id": cid, "hub_id": hid, "delivered": ret_c.duplicate(), "share_paid": share_paid, "rotations": int(hst["rotations"]), "op_id": home_op})

	# Standing Order re-booking with strict finite stock & guardrail checks (pauses cleanly with reason instead of emptying yard!)
	if bool(rt.get("standing", false)) and not rspec.is_empty() and str(rt.get("divert_hub_id", "")) != "first_light":
		var next_debit := _check_and_debit_leg_inputs(rspec, cid, save, hubs, int(rt.get("min_home_stock", 0)), int(rt.get("max_buy_price", 0)), int(rt.get("min_margin", 0)))
		if bool(next_debit.get("ok", false)):
			var next_op := "flt_%s_%s_%d" % [cid, hid, save.next_lot_id]
			save.next_lot_id += 1
			rt["stage"] = "assigned"
			rt["progress"] = 0.0
			rt["stage_t"] = 0.0
			rt["elapsed_s"] = 0.0
			rt["outbound_cargo"] = (next_debit["outbound_cargo"] as Dictionary).duplicate()
			rt["return_cargo"] = {}
			rt["reserved_scrip"] = int(next_debit["reserved_scrip"])
			rt["used_drum"] = bool(next_debit["used_drum"])
			rt["fuel_cash"] = int(next_debit["fuel_cash"])
			rt["aborted"] = false
			rt["pilot_share"] = int(next_debit["pilot_share"])
			rt["settled_hub"] = false
			rt["settled_home"] = false
			rt["divert_hub_id"] = ""
			rt["pause_reason"] = ""
			rt["leg_op_id"] = next_op
			hst["berth_id"] = "in_flight"
			return
		else:
			rt["stage"] = "paused"
			rt["progress"] = 0.0
			rt["pause_reason"] = str(next_debit.get("reason", "Standing order paused"))
			event_log.append({"clock": snappedf(clock, 0.01), "event": "standing_paused", "craft_id": cid, "reason": str(rt["pause_reason"])})
	else:
		rt["stage"] = "relieved"
		rt["progress"] = 0.0
		rt["pause_reason"] = "Rotation complete — pilot relieved"

	# Relieved or paused: free the pilot back onto First Light Wharf & rebuild visual fleet!
	if visitors != null and visitors.has_method("sync_residents"):
		for cn in visitors._crew_nodes:
			if str(cn.get("id", "")) == str(rt.get("pilot_id", "")):
				var rn: Node3D = cn.get("node") as Node3D
				if rn != null and is_instance_valid(rn):
					rn.visible = true
				cn["state"] = "IDLE"
				cn["task"] = "Relieved from %s" % sp_name

func step(dt: float, clock: float, save, logistics = null, hubs = null, visitors = null, sky_clock = null, player_pos := Vector3.ZERO, bay_builder = null) -> void:
	if save == null:
		return
	ensure_hull_states(save)

	# 1. Tick visible Hangar Maintenance checks (restores rotations=0, service_due=false!)
	var any_maint := false
	var maint_text := "HANGAR MAINTENANCE BAY · READY"
	var maint_finished := false
	for cid_v in save.owned_craft:
		var cid := str(cid_v)
		var hs: Dictionary = hull_state(save, cid)
		if bool(hs.get("in_maintenance", false)):
			any_maint = true
			hs["maint_left_s"] = maxf(0.0, float(hs.get("maint_left_s", 0.0)) - dt)
			maint_text = "SERVICING %s · %.0fs" % [str(spec_for(cid)["name"]).to_upper(), ceilf(float(hs["maint_left_s"]))]
			if float(hs["maint_left_s"]) <= 0.0:
				hs["in_maintenance"] = false
				hs["rotations"] = 0
				hs["service_due"] = false
				hs["maint_crew_id"] = ""
				hs["berth_id"] = "first_light_slip" if cid == str(save.craft_id) else "first_light_berth2"
				last_delivery_msg = "%s completed Hangar Maintenance check — restored to 100%% speed!" % str(spec_for(cid)["name"])
				event_log.append({"clock": snappedf(clock, 0.01), "event": "maint_done", "craft_id": cid})
				maint_finished = true
	if maint_spark_node != null:
		maint_spark_node.visible = any_maint
		if any_maint:
			var pulse := 0.85 + 0.42 * absf(sin(clock * 15.0))
			maint_spark_node.scale = Vector3.ONE * pulse
			maint_spark_node.rotation.y = clock * 4.5
	if maint_label != null:
		maint_label.text = maint_text
	if maint_finished:
		rebuild_from_save(save, bay_builder)

	# 2. Advance every active physical scheduled flight identically regardless of camera distance (Near/Distant parity!)
	var squall := 0.0
	if sky_clock != null and sky_clock.has_method("squall_level"):
		squall = float(sky_clock.squall_level(clock))
	var wind_factor := clampf(1.0 - squall * 0.24, 0.72, 1.0)
	var need_rebuild := false

	for ap in ai_pilots:
		var rt: Dictionary = ap.get("save_ref", {})
		if rt.is_empty():
			continue
		var st := str(rt.get("stage", "outbound"))
		if st in ["paused", "relieved"]:
			continue
		var cid := str(ap["craft_id"])
		var hst := hull_state(save, cid)
		var wear_mult := SERVICE_SLOW_MULT if bool(hst.get("service_due", false)) else 1.0
		var spd_mult: float = float(ap.get("speed_mult", 1.0)) * wear_mult * wind_factor
		var base_s: float = maxf(6.0, float(ap.get("base_flight_s", CYCLE_SECONDS)))
		var p := float(rt.get("progress", 0.0))

		# Holding at home dock due to full storage backpressure: re-check dock capacity safely!
		if st == "holding" and p >= 0.94 and bool(rt.get("settled_hub", false)):
			_execute_home_settlement(rt, save, logistics, hubs, bay_builder, visitors, clock)
			if str(rt.get("stage", "")) in ["paused", "relieved"]:
				need_rebuild = true
				continue
		# Weather holding if severe squall (> 0.72) strikes right before outbound departure/berthing
		elif squall > 0.72 and st in ["outbound", "holding"] and p >= 0.42 and p < 0.48:
			rt["stage"] = "holding"
			rt["elapsed_s"] = float(rt.get("elapsed_s", 0.0)) + dt
		else:
			p += (dt * spd_mult) / base_s
			rt["elapsed_s"] = float(rt.get("elapsed_s", 0.0)) + dt
			if p < 0.03:
				rt["stage"] = "assigned"
			elif p < 0.10:
				rt["stage"] = "loading"
			elif p < 0.48:
				rt["stage"] = "diverted" if not str(rt.get("divert_hub_id", "")).is_empty() else "outbound"
			elif p < 0.54:
				rt["stage"] = "berthed"
			elif p < 0.56:
				rt["stage"] = "accepted"
				_execute_hub_exchange(rt, save, hubs, clock)
			elif p < 0.96:
				if not bool(rt.get("settled_hub", false)):
					_execute_hub_exchange(rt, save, hubs, clock)
				rt["stage"] = "returning"
			else:
				if not bool(rt.get("settled_hub", false)):
					_execute_hub_exchange(rt, save, hubs, clock)
				rt["progress"] = 1.0
				_execute_home_settlement(rt, save, logistics, hubs, bay_builder, visitors, clock)
				if str(rt.get("stage", "")) in ["paused", "relieved"]:
					need_rebuild = true
					continue
				p = float(rt.get("progress", 0.0))

		rt["progress"] = clampf(p, 0.0, 1.0)
		ap["progress"] = float(rt["progress"])

		# Update 3D aircraft node position along exact surveyed waypoints (ONLY toggling node.visible by distance!)
		var wps: Array = ap.get("waypoints", [])
		var pos := _sample_route_pos(rt)
		var hvec := Vector3(0.0, 0.0, -1.0)
		if p >= 0.10 and p <= 0.48:
			hvec = _sample_polyline_dir(wps, (p - 0.10) / 0.38, true)
		elif p >= 0.56 and p <= 0.96:
			hvec = _sample_polyline_dir(wps, (p - 0.56) / 0.40, false)
		var node: Node3D = ap["node"]
		if node != null and is_instance_valid(node):
			node.position = pos + Vector3(0.0, sin(clock * 2.0) * 0.18 if p > 0.10 and p < 0.96 else 0.0, 0.0)
			if hvec.length_squared() > 0.01:
				var pitch_a := clampf(hvec.y * 0.65, -0.18, 0.18)
				var bank_a := 0.20 if str(rt.get("stage", "")) == "holding" else (0.12 if absf(p - 0.52) < 0.05 else 0.0)
				# Aircraft GLBs face local -Z (matching flight.gd plane.rotation.y = -yaw where fwd = (sin(y), 0, -cos(y))!)
				node.rotation = Vector3(pitch_a, atan2(-hvec.x, -hvec.z), bank_a)
			var is_near := (visibility_mode == "near") or (visibility_mode == "auto" and pos.distance_to(player_pos) <= NEAR_VISIBILITY_RADIUS_M)
			node.visible = is_near
			if is_near:
				for pr in ap["props"]:
					(pr as Node3D).rotation.z += dt * 36.0
				var tag_lbl: Label3D = ap.get("tag") as Label3D
				if tag_lbl != null:
					tag_lbl.text = "%s (%s) · %s" % [str(spec_for(cid)["name"]).to_upper(), resident_name_for(save, str(rt.get("pilot_id", ""))), str(rt.get("stage", "")).to_upper()]
			if pos.distance_to(player_pos) <= 280.0:
				rt["saw_player_wake"] = true

	if need_rebuild:
		rebuild_from_save(save, bay_builder)
