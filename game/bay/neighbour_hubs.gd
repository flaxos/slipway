extends Node3D
## Sprint P7 · Authored Archipelago Neighbour Hubs (Barnacle Jack's, Wren's Grotto,
## Kiln Bay, Port Orlov & Blackwater Cove). Turn destinations into living neighbours for
## specialty regional cargo (Caldera Silk, Volcanic Ore), high-value commerce, specialist
## harbour crew recruitment, and Tier 3-5 blueprints.

const Region = preload("res://game/region.gd")
const Blackwater = preload("res://game/world/blackwater_layout.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const Palette = preload("res://game/palette.gd")

const HUB_DOCK_RADIUS := 68.0

const HUBS := [
	{
		"id": "jacks",
		"name": "Barnacle Jack's Yard",
		"subtitle": "Sunbreak Timber & Hardware Slip",
		"pos": Vector3(0.0, 0.9, 10.0),
		"specialty": {"label": "Load Driftwood Bundles (+4 Driftwood · 1 Rope)", "give": {"driftwood": 4}, "cost": {"rope": 1}},
		"trade": {"label": "Sell 1 Brass Fitting (+32 scrip)", "inputs": {"fittings": 1}, "scrip": 32},
		"blueprint": {"id": "bp_warehouse_depot", "label": "Blueprint: Timber Warehouse Depot", "cost_scrip": 18, "unlocks": ["warehouse_depot"]},
		"recruit": {"id": "crew_ivo", "name": "Bosun Ivo", "role": "Flak & Yard Boss (+25% Turret fire)", "cost_scrip": 22},
	},
	{
		"id": "wrens",
		"name": "Wren's Grotto",
		"subtitle": "Solstice Silk & Windcraft Cove",
		"pos": Vector3(82.0, 0.9, -310.0),
		"specialty": {"label": "Load Caldera Silk (+2 Silk · Free Sample / Trade)", "give": {"caldera_silk": 2}, "cost": {}},
		"trade": {"label": "Sell 2 Milled Planks (+26 scrip)", "inputs": {"planks": 2}, "scrip": 26},
		"blueprint": {"id": "bp_hangar_slip", "label": "Blueprint: Twin-Door Seaplane Hangar", "cost_scrip": 20, "unlocks": ["hangar_slip"]},
		"recruit": {"id": "crew_lin", "name": "Sora's Lin", "role": "Grotto Salvager (+25% Scrap yield)", "cost_scrip": 22},
	},
	{
		"id": "kiln",
		"name": "Kiln Bay Furnace Slip",
		"subtitle": "Volcanic Caldera Ore & Boiler Works",
		"pos": Vector3(1149.0, 0.9, -261.0),
		"specialty": {"label": "Load Volcanic Ore (+2 Volcanic Ore · Free Dock Load)", "give": {"volcanic_ore": 2}, "cost": {}},
		"trade": {"label": "Sell 2 Scrap + 1 Fitting (+38 scrip)", "inputs": {"scrap": 2, "fittings": 1}, "scrip": 38},
		"blueprint": {"id": "bp_foundry_smelter", "label": "Blueprint: Airship Sky Mast Charter", "cost_scrip": 24, "unlocks": ["airship_mast"]},
		"recruit": {"id": "crew_bran", "name": "Stoker Bran", "role": "Boiler Engineer (+15% Haul & Steam)", "cost_scrip": 24},
	},
	{
		"id": "orlov",
		"name": "Port Orlov Citadel",
		"subtitle": "Emerald Basin Commerce & Admiralty Wharf",
		"pos": Vector3(-1180.0, 0.9, -1380.0),
		"specialty": {"label": "Import High-Loom Caldera Silk (+2 Silk · 1 Brass)", "give": {"caldera_silk": 2}, "cost": {"brass": 1}},
		"trade": {"label": "Export 2 Caldera Silk -> Orlov Market (+48 scrip)", "inputs": {"caldera_silk": 2}, "scrip": 48},
		"blueprint": {"id": "bp_trading_port_pack", "label": "Blueprint: Trading Port Market Hall", "cost_scrip": 22, "unlocks": ["market_hall", "hangar_slip"]},
		"recruit": {"id": "crew_nadia", "name": "Nadia", "role": "Orlov Gunnery Officer", "cost_scrip": 25},
	},
	{
		"id": "blackwater",
		"name": "Blackwater Smuggler Cave",
		"subtitle": "Subterranean Cavern & Relic Contraband Pier",
		"pos": Vector3(-780.0, 0.9, 2390.0),
		"specialty": {"label": "Salvage Cave Relics (+2 Brass +1 Volcanic Ore · Free)", "give": {"brass": 2, "volcanic_ore": 1}, "cost": {}},
		"trade": {"label": "Fence 2 Volcanic Ore -> Blackwater (+44 scrip)", "inputs": {"volcanic_ore": 2}, "scrip": 44},
		"blueprint": {"id": "bp_smuggler_mast", "label": "Blueprint: Outpost Signal Mast", "cost_scrip": 20, "unlocks": ["outpost_beacon"]},
		"recruit": {"id": "crew_bruno", "name": "Bruno", "role": "Cavern Rig Master", "cost_scrip": 24},
	},
]

var compass_idx := 0  ## 0 = First Light Bay, 1..5 = HUBS[0..4]
var _markers: Node3D
var _npr = null

func setup(npr_pipeline) -> void:
	_npr = npr_pipeline
	_markers = Node3D.new()
	_markers.name = "NeighbourHubBeacons"
	add_child(_markers)
	var post_m := _std(Color("#523a28"), 0.85)
	var lamp_m := StandardMaterial3D.new()
	lamp_m.albedo_color = Palette.AMBER_GLOW
	lamp_m.emission_enabled = true
	lamp_m.emission = Palette.AMBER_GLOW
	lamp_m.emission_energy_multiplier = 1.9
	for h in HUBS:
		var marker := Node3D.new()
		marker.position = (h["pos"] as Vector3) + Vector3(0, 0, -4.0)
		_markers.add_child(marker)
		var buoy := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.35
		cm.bottom_radius = 0.55
		cm.height = 3.2
		cm.radial_segments = 8
		buoy.mesh = cm
		buoy.material_override = post_m
		buoy.position = Vector3(0, 1.4, 0)
		marker.add_child(buoy)
		var lantern := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.65, 0.72, 0.65)
		lantern.mesh = bm
		lantern.material_override = lamp_m
		lantern.position = Vector3(0, 3.3, 0)
		marker.add_child(lantern)
		var lbl := Label3D.new()
		lbl.text = str(h["name"])
		lbl.font_size = 72
		lbl.pixel_size = 0.012
		lbl.modulate = Palette.BRASS_BRIGHT
		lbl.position = Vector3(0, 4.6, 0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marker.add_child(lbl)
	if _npr != null:
		_npr.convert_subtree(_markers)

func _std(col: Color, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m

func cycle_compass_target() -> Dictionary:
	compass_idx = (compass_idx + 1) % (HUBS.size() + 1)
	return active_compass_target()

func active_compass_target() -> Dictionary:
	if compass_idx <= 0:
		return {"name": "First Light Bay", "pos": FirstLightBay.CENTER + Vector3(0, 0, 30)}
	var h: Dictionary = HUBS[compass_idx - 1]
	return {"name": str(h["name"]), "pos": h["pos"]}

func nearest_hub(world_pos: Vector3, reach := HUB_DOCK_RADIUS) -> Dictionary:
	var best := {}
	var best_d := reach
	for h in HUBS:
		var p: Vector3 = h["pos"]
		var d := Vector2(world_pos.x - p.x, world_pos.z - p.z).length()
		if d < best_d and world_pos.y <= 34.0:
			best_d = d
			best = h
	return best

func do_specialty(hub_id: String, save) -> Dictionary:
	var h := _by_id(hub_id)
	if h.is_empty() or save == null:
		return {"ok": false, "reason": "No hub"}
	var sp: Dictionary = h["specialty"]
	var cost: Dictionary = sp["cost"]
	for k in cost:
		if int(save.resources.get(k, 0)) < int(cost[k]):
			return {"ok": false, "reason": "Need %d %s" % [int(cost[k]), str(k).capitalize()]}
	for k in cost:
		save.resources[k] = int(save.resources[k]) - int(cost[k])
	var give: Dictionary = sp["give"]
	var parts: Array[String] = []
	for k in give:
		save.resources[k] = mini(99999, int(save.resources.get(k, 0)) + int(give[k]))
		parts.append("+%d %s" % [int(give[k]), str(k).replace("_", " ").capitalize()])
	return {"ok": true, "msg": "Loaded %s from %s!" % [", ".join(parts), str(h["name"])]}

func do_trade(hub_id: String, save) -> Dictionary:
	var h := _by_id(hub_id)
	if h.is_empty() or save == null:
		return {"ok": false, "reason": "No hub"}
	var tr: Dictionary = h["trade"]
	var ins: Dictionary = tr["inputs"]
	for k in ins:
		if int(save.resources.get(k, 0)) < int(ins[k]):
			return {"ok": false, "reason": "Need %d %s" % [int(ins[k]), str(k).replace("_", " ").capitalize()]}
	for k in ins:
		save.resources[k] = int(save.resources[k]) - int(ins[k])
	var earn := int(tr["scrip"])
	save.scrip += earn
	save.trade_income += earn
	return {"ok": true, "msg": "Commerce with %s: +%d scrip!" % [str(h["name"]), earn]}

func do_blueprint(hub_id: String, save) -> Dictionary:
	var h := _by_id(hub_id)
	if h.is_empty() or save == null:
		return {"ok": false, "reason": "No hub"}
	var bp: Dictionary = h["blueprint"]
	var unlocks: Array = bp["unlocks"]
	var all_owned := true
	for uid in unlocks:
		if not str(uid) in save.unlocked_blueprints:
			all_owned = false
	if all_owned:
		return {"ok": false, "reason": "Blueprint already unlocked"}
	var cost := int(bp["cost_scrip"])
	if int(save.scrip) < cost:
		return {"ok": false, "reason": "Need %d scrip (trade goods [2] first)" % cost}
	save.scrip -= cost
	for uid in unlocks:
		if not str(uid) in save.unlocked_blueprints:
			save.unlocked_blueprints.append(str(uid))
	return {"ok": true, "msg": "Unlocked %s!" % str(bp["label"])}

func do_recruit(hub_id: String, save, max_berths: int) -> Dictionary:
	var h := _by_id(hub_id)
	if h.is_empty() or save == null:
		return {"ok": false, "reason": "No hub"}
	var rec: Dictionary = h["recruit"]
	for r in save.residents:
		if str(r.get("id", "")) == str(rec["id"]):
			return {"ok": false, "reason": "%s already serves at First Light Bay!" % str(rec["name"])}
	if save.residents.size() >= max_berths:
		return {"ok": false, "reason": "Full berths (%d/%d) — build Bunkhouse!" % [save.residents.size(), max_berths]}
	var cost := int(rec["cost_scrip"])
	if int(save.scrip) < cost:
		return {"ok": false, "reason": "Need %d scrip to hire %s" % [cost, str(rec["name"])]}
	save.scrip -= cost
	save.residents.append({"id": str(rec["id"]), "name": str(rec["name"]), "role": str(rec["role"])})
	return {"ok": true, "msg": "Recruited %s from %s!" % [str(rec["name"]), str(h["name"])]}

func _by_id(hub_id: String) -> Dictionary:
	for h in HUBS:
		if str(h["id"]) == hub_id:
			return h
	return {}
