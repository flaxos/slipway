extends Node3D
## Sprint P8 · Ownable Archipelago Aircraft Fleet (Albatross, Moth, Gannet, Sovereign)
## & Hired AI Supply-Run Pilots flying live round trips between First Light Bay and Neighbour Hubs.

const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const Palette = preload("res://game/palette.gd")

const CYCLE_SECONDS := 18.0

const CRAFT_SPECS := {
	"albatross": {
		"name": "Albatross",
		"glb": "res://game/assets/aircraft/albatross.glb",
		"cost_scrip": 0,
		"summary": "Balanced Twin-Boom Flying Boat · 214 km/h · 2 Sling Pods",
		"sling_cap": 2,
		"ai_speed_mult": 1.0,
		"ai_yield_mult": 1,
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
		"glb": "res://game/assets/aircraft/moth.glb",
		"cost_scrip": 30,
		"summary": "Agile STOL Courier · 240 km/h · +24% Turn · +15% AI Speed",
		"sling_cap": 2,
		"ai_speed_mult": 1.15,
		"ai_yield_mult": 1,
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
		"glb": "res://game/assets/aircraft/gannet.glb",
		"cost_scrip": 42,
		"summary": "High-Speed Twin-Float Racer · 281 km/h · +38% AI Express",
		"sling_cap": 2,
		"ai_speed_mult": 1.38,
		"ai_yield_mult": 1,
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
		"glb": "res://game/assets/aircraft/sovereign.glb",
		"cost_scrip": 60,
		"summary": "Heavy Quad-Diesel Clipper · 196 km/h · 4 Sling Pods · 2x AI Haul",
		"sling_cap": 4,
		"ai_speed_mult": 0.88,
		"ai_yield_mult": 2,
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

const ROUTES := [
	{"hub_id": "wrens", "name": "Wren's Grotto", "dest": Vector3(82.0, 42.0, -310.0), "yield": {"caldera_silk": 2}},
	{"hub_id": "kiln", "name": "Kiln Bay", "dest": Vector3(1149.0, 48.0, -261.0), "yield": {"volcanic_ore": 2}},
	{"hub_id": "jacks", "name": "Barnacle Jack's", "dest": Vector3(0.0, 32.0, 10.0), "yield": {"driftwood": 3, "scrap": 2}},
]

var ai_pilots: Array[Dictionary] = []
var parked_nodes: Array[Node3D] = []
var second_berth_root: Node3D
var second_berth_pos := FirstLightBay.CENTER + Vector3(36.0, 0.85, 24.0)
var deliveries_total := 0
var last_delivery_msg := ""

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

func _build_second_overnight_berth() -> void:
	## Sprint 04 · Visible second overnight aircraft berth unlocked when Twin Seaplane Hangar is built.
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
	# Floating fender boom + mooring dolphin pilings + glowing berth beacon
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
	var lbl := Label3D.new()
	lbl.text = "OVERNIGHT BERTH #2 · HANGAR SLIP"
	lbl.font_size = 36
	lbl.pixel_size = 0.0085
	lbl.modulate = Color("#ffe394")
	lbl.position = Vector3(-6.2, 4.4, -4.2)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	second_berth_root.add_child(lbl)
	if _npr != null:
		_npr.convert_subtree(second_berth_root)

static func load_craft_model(craft_id: String, props_out: Array[Node3D]) -> Node3D:
	var sp: Dictionary = CRAFT_SPECS.get(craft_id, CRAFT_SPECS["albatross"])
	var path := str(sp["glb"])
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var root := Node3D.new()
	root.name = "Model_" + craft_id
	if doc.append_from_file(path, st) == OK:
		var loaded := doc.generate_scene(st) as Node3D
		if loaded != null:
			root.add_child(loaded)
			for detail in loaded.find_children("CloseDetail*", "MeshInstance3D", true, false):
				detail.visibility_range_end = 90.0
				detail.visibility_range_end_margin = 12.0
			for candidate in loaded.find_children("Prop*", "Node3D", true, false):
				if not candidate.name.contains("_"):
					props_out.append(candidate)
	return root

func near_hangar(foot_pos: Vector3, bay_builder) -> bool:
	if bay_builder == null:
		return false
	for rec in bay_builder.pieces_with_tag("hangar"):
		var p: Vector3 = rec["pos"]
		if absf(p.y - foot_pos.y) <= 3.0 and Vector2(p.x - foot_pos.x, p.z - foot_pos.z).length() <= 7.0:
			return true
	return false

func buy_or_select_craft(craft_id: String, save, bay_builder) -> Dictionary:
	if not CRAFT_SPECS.has(craft_id) or save == null:
		return {"ok": false, "reason": "Unknown aircraft"}
	if bay_builder == null or bay_builder.count_with_tag("hangar") < 1:
		return {"ok": false, "reason": "Build Twin Seaplane Hangar first!"}
	var sp: Dictionary = CRAFT_SPECS[craft_id]
	var action := "selected"
	if not craft_id in save.owned_craft:
		var cost := int(sp["cost_scrip"])
		if int(save.scrip) < cost:
			return {"ok": false, "reason": "Need %d scrip to commission %s" % [cost, str(sp["name"])]}
		save.scrip -= cost
		save.owned_craft.append(craft_id)
		action = "commissioned"
	save.craft_id = craft_id
	return {"ok": true, "action": action, "name": str(sp["name"]), "msg": "%s %s (%s) at First Light Slip!" % [action.capitalize(), str(sp["name"]), str(sp["summary"])]}

func dispatch_supply_route(craft_id: String, hub_id: String, save, bay_builder) -> Dictionary:
	if save == null or bay_builder == null:
		return {"ok": false, "reason": "No save"}
	if bay_builder.count_with_tag("hangar") < 1:
		return {"ok": false, "reason": "Build Twin Seaplane Hangar to dispatch pilots"}
	if save.residents.is_empty():
		return {"ok": false, "reason": "Recruit at least 1 resident crew before assigning pilot route"}
	if not craft_id in save.owned_craft:
		return {"ok": false, "reason": "Commission %s before dispatching it" % craft_id}
	for r in save.supply_routes:
		if str(r["craft_id"]) == craft_id:
			return {"ok": false, "reason": "%s is already running a supply flight!" % craft_id.capitalize()}
	save.supply_routes.append({
		"id": "sr_%d" % (save.supply_routes.size() + 1),
		"craft_id": craft_id,
		"hub_id": hub_id,
		"progress": 0.0,
	})
	rebuild_from_save(save, bay_builder)
	var hname := hub_id.capitalize()
	for rt in ROUTES:
		if str(rt["hub_id"]) == hub_id:
			hname = str(rt["name"])
	return {"ok": true, "msg": "Dispatched AI Supply Pilot flying %s <-> %s!" % [craft_id.capitalize(), hname]}

func rebuild_from_save(save, bay_builder) -> void:
	if _parked_root != null:
		for c in _parked_root.get_children(): c.queue_free()
	if _ai_root != null:
		for c in _ai_root.get_children(): c.queue_free()
	parked_nodes.clear()
	ai_pilots.clear()
	if save == null:
		return

	var busy_craft := {}
	busy_craft[save.craft_id] = true
	for r in save.supply_routes:
		var cid := str(r["craft_id"])
		busy_craft[cid] = true
		var hid := str(r["hub_id"])
		var dest := FirstLightBay.CENTER + Vector3(120, 42, -320)
		var r_yield := {"volcanic_ore": 2}
		var r_name := hid.capitalize()
		for spec in ROUTES:
			if str(spec["hub_id"]) == hid:
				dest = spec["dest"]
				r_yield = (spec["yield"] as Dictionary).duplicate()
				r_name = str(spec["name"])
		var props: Array[Node3D] = []
		var node := load_craft_model(cid, props)
		_ai_root.add_child(node)
		if _npr != null:
			_npr.convert_subtree(node)
		var sp_craft: Dictionary = spec_for(cid)
		ai_pilots.append({
			"id": str(r.get("id", cid)),
			"craft_id": cid,
			"hub_name": r_name,
			"dest": dest,
			"yield": r_yield,
			"speed_mult": float(sp_craft.get("ai_speed_mult", 1.0)),
			"yield_mult": int(sp_craft.get("ai_yield_mult", 1)),
			"progress": float(r.get("progress", 0.0)),
			"node": node,
			"props": props,
			"save_ref": r,
		})

	var has_hangar: bool = bay_builder != null and int(bay_builder.count_with_tag("hangar")) >= 1
	if second_berth_root != null:
		second_berth_root.visible = has_hangar
	var park_idx := 0
	for cid_v in save.owned_craft:
		var cid := str(cid_v)
		if busy_craft.has(cid):
			continue
		var props: Array[Node3D] = []
		var m := load_craft_model(cid, props)
		m.position = second_berth_pos + Vector3(float(park_idx) * 14.0, 0.0, float(park_idx) * 8.0)
		m.rotation.y = 0.22
		_parked_root.add_child(m)
		if _npr != null:
			_npr.convert_subtree(m)
		parked_nodes.append(m)
		park_idx += 1

func step(dt: float, clock: float, save, logistics = null) -> void:
	var home_air := FirstLightBay.CENTER + Vector3(-12.0, 1.2, -16.0)
	for ap in ai_pilots:
		var spd_mult: float = float(ap.get("speed_mult", 1.0))
		var y_mult: int = maxi(1, int(ap.get("yield_mult", 1)))
		var p := float(ap["progress"]) + (dt * spd_mult) / CYCLE_SECONDS
		if p >= 1.0:
			p = fmod(p, 1.0)
			if save != null:
				var y: Dictionary = ap["yield"]
				var got: Array[String] = []
				for k in y:
					var gain: int = int(y[k]) * y_mult
					save.resources[k] = mini(99999, int(save.resources.get(k, 0)) + gain)
					got.append("+%d %s" % [gain, str(k).replace("_", " ").capitalize()])
				if logistics != null:
					logistics.sync_stockpiles(save)
				deliveries_total += 1
				var sp_name: String = str(spec_for(str(ap["craft_id"]))["name"])
				last_delivery_msg = "AI Supply %s returned from %s (%s)!" % [sp_name, str(ap["hub_name"]), ", ".join(got)]
		ap["progress"] = p
		if ap.has("save_ref"):
			(ap["save_ref"] as Dictionary)["progress"] = snappedf(p, 0.001)

		var dest: Vector3 = ap["dest"]
		var node: Node3D = ap["node"]
		var pos: Vector3
		var heading_vec: Vector3
		if p < 0.25:
			var t := p / 0.25
			pos = home_air.lerp(home_air + Vector3(0.0, 36.0, -90.0), t)
			heading_vec = Vector3(0, 0.35, -1)
		elif p < 0.72:
			var t := (p - 0.25) / 0.47
			var out_mid := home_air + Vector3(0.0, 42.0, -95.0)
			var back_pt := out_mid.lerp(dest, sin(t * PI))
			pos = back_pt
			heading_vec = (dest - home_air) if t < 0.5 else (home_air - dest)
		else:
			var t := (p - 0.72) / 0.28
			pos = (home_air + Vector3(-28.0, 32.0, -85.0)).lerp(home_air, t)
			heading_vec = home_air - pos
		node.position = pos + Vector3(0, sin(clock * 2.0) * 0.15, 0)
		if heading_vec.length_squared() > 0.05:
			node.rotation = Vector3(0.04 if p < 0.72 else -0.05, atan2(-heading_vec.x, heading_vec.z), 0.12 if absf(p - 0.5) < 0.1 else 0.0)
		for pr in ap["props"]:
			(pr as Node3D).rotation.z += dt * 36.0
