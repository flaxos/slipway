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
const BOOM_PERIOD_S := 180.0
const BOOM_BONUS_MULT := 1.35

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
var _beacon_labels: Dictionary = {}
var _beacon_lamps: Dictionary = {}
var _npr = null

static func boom_hub_id(clock: float) -> String:
	var idx: int = int(floor(maxf(0.0, clock) / BOOM_PERIOD_S)) % HUBS.size()
	return str(HUBS[idx]["id"])

static func boom_time_left(clock: float) -> float:
	return BOOM_PERIOD_S - fmod(maxf(0.0, clock), BOOM_PERIOD_S)

static func boom_hub(clock: float) -> Dictionary:
	var bid := boom_hub_id(clock)
	for h in HUBS:
		if str(h["id"]) == bid:
			return h
	return HUBS[0]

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
		lantern.material_override = lamp_m.duplicate()
		lantern.position = Vector3(0, 3.3, 0)
		marker.add_child(lantern)
		_beacon_lamps[str(h["id"])] = lantern
		var lbl := Label3D.new()
		lbl.text = str(h["name"])
		lbl.font_size = 72
		lbl.pixel_size = 0.012
		lbl.modulate = Palette.BRASS_BRIGHT
		lbl.position = Vector3(0, 4.6, 0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marker.add_child(lbl)
		_beacon_labels[str(h["id"])] = lbl
	if _npr != null:
		_npr.convert_subtree(_markers)

func sync_boom_beacons(clock: float) -> void:
	var bid := boom_hub_id(clock)
	var pulse := 0.5 + 0.5 * sin(clock * 4.2)
	for h in HUBS:
		var hid := str(h["id"])
		var is_boom := (hid == bid)
		var lbl: Label3D = _beacon_labels.get(hid)
		if lbl != null and is_instance_valid(lbl):
			lbl.text = "%s\n★ PORT BOOM +35%%" % str(h["name"]) if is_boom else str(h["name"])
			lbl.modulate = Color("#ffe57f") if is_boom else Palette.BRASS_BRIGHT
		var lamp: MeshInstance3D = _beacon_lamps.get(hid)
		if lamp != null and is_instance_valid(lamp):
			lamp.scale = Vector3.ONE * (1.28 + 0.16 * pulse if is_boom else 1.0)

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

func do_specialty(hub_id: String, save, vehicle: String) -> Dictionary:
	var h := _by_id(hub_id)
	if h.is_empty() or save == null:
		return {"ok": false, "reason": "No hub"}
	if vehicle not in ["skiff", "craft"]:
		return {"ok": false, "reason": "Bring your skiff or a landed seaplane alongside to load cargo."}
	if save.regional_loads.has(vehicle):
		return {"ok": false, "reason": "Cargo locker full. Unload at First Light Wharf before taking another load."}
	var sp: Dictionary = h["specialty"]
	var cost: Dictionary = sp["cost"]
	for k in cost:
		if int(save.resources.get(k, 0)) < int(cost[k]):
			return {"ok": false, "reason": "Need %d %s" % [int(cost[k]), str(k).capitalize()]}
	for k in cost:
		save.resources[k] = int(save.resources[k]) - int(cost[k])
	save.regional_loads[vehicle] = hub_id
	return {"ok": true, "msg": "Loaded %s. Return to First Light Wharf to unload." % cargo_label(hub_id)}

static func cargo_label(hub_id: String) -> String:
	var h := _by_id(hub_id)
	if h.is_empty():
		return ""
	var goods: Dictionary = h["specialty"]["give"]
	var parts: Array[String] = []
	for k in goods:
		parts.append("%d %s" % [int(goods[k]), str(k).replace("_", " ").capitalize()])
	return " + ".join(parts)

func unload_specialty(save, vehicle: String) -> Dictionary:
	var hub_id: String = save.regional_loads.get(vehicle, "")
	var h := _by_id(hub_id)
	if h.is_empty():
		return {"ok": false, "reason": "No regional cargo aboard."}
	var goods: Dictionary = h["specialty"]["give"]
	for k in goods:
		if int(save.resources[k]) + int(goods[k]) > 99999:
			return {"ok": false, "reason": "Stockpile full. Make room for %s." % cargo_label(hub_id)}
	for k in goods:
		save.resources[k] += int(goods[k])
	save.regional_loads.erase(vehicle)
	return {"ok": true, "msg": "First Light stockpile received %s from %s." % [cargo_label(hub_id), h["name"]]}

func trade_payout(hub_id: String, clock := -1.0) -> Dictionary:
	var h := _by_id(hub_id)
	if h.is_empty():
		return {"base": 0, "payout": 0, "is_boom": false}
	var tr: Dictionary = h["trade"]
	var base_earn: int = int(tr["scrip"])
	var is_boom: bool = (clock >= 0.0 and hub_id == boom_hub_id(clock))
	var earn: int = roundi(float(base_earn) * BOOM_BONUS_MULT) if is_boom else base_earn
	return {"base": base_earn, "payout": earn, "is_boom": is_boom}

func do_trade(hub_id: String, save, clock := -1.0) -> Dictionary:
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
	var pay_info: Dictionary = trade_payout(hub_id, clock)
	var earn: int = int(pay_info["payout"])
	var is_boom: bool = bool(pay_info["is_boom"])
	save.scrip += earn
	save.trade_income += earn
	var suffix := " [PORT BOOM +35%!]" if is_boom else ""
	return {"ok": true, "payout": earn, "is_boom": is_boom, "msg": "Commerce with %s: +%d scrip%s" % [str(h["name"]), earn, suffix]}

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

static func _by_id(hub_id: String) -> Dictionary:
	for h in HUBS:
		if str(h["id"]) == hub_id:
			return h
	return {}
