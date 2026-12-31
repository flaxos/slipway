extends Node3D
## Sprint P10 · Tier 5 Sky Harbour & Airship Mooring Mast Operations.
## When Airship Mooring Mast (#21) is constructed, calls colossal 310 m CSS Sovereign Dawn
## down from sky patrol to moor cleanly against First Light Bay's sky-mast as a walkable
## mobile workshop, high-altitude rigging mill, and bulk regional charter freighter (+65 scrip).

const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const Leviathan = preload("res://game/leviathan_carrier.gd")
const Palette = preload("res://game/palette.gd")

const CHARTER_DURATION := 7.5
const CHARTER_PAY := 65
const APPROACH_DURATION := 3.5

const BULK_RECIPES := [
	{
		"id": "sky_smelt_bulk",
		"label": "Sky-Foundry Refit (2 Volcanic Ore + 1 Scrap -> +4 Fittings + 3 Planks)",
		"in": {"volcanic_ore": 2, "scrap": 1},
		"out": {"fittings": 4, "planks": 3},
	},
	{
		"id": "sky_rig_bulk",
		"label": "Spin High-Alt Cordage (2 Caldera Silk -> +4 Cable Spools + 2 Rope)",
		"in": {"caldera_silk": 2},
		"out": {"rope": 2},
		"spools": 4,
	},
]

const CHARTER_COST := {"caldera_silk": 1, "volcanic_ore": 1}

const REFIT_SPECS := {
	"broadsides": {
		"name": "Brass Broadside Capacitors",
		"cost_scrip": 45,
		"summary": "40% faster broadside reload & 65 dmg x 6 shells",
	},
	"hangar_crane": {
		"name": "Port Hangar Gantry Crane",
		"cost_scrip": 55,
		"summary": "+25% Bulk Sky Charter payout (81 scrip) & +2 Ironhook vault salvage",
	},
}

var dock_state := "patrol"  ## "patrol" | "approaching" | "docked"
var approach_t := 0.0
var _approach_from := Vector3.ZERO
var _approach_yaw := 0.0

var charter_active := false
var charter_progress := 0.0
var charters_completed := 0
var last_event_msg := ""

var _bridge_root: Node3D
var _hawser_mesh: MeshInstance3D
var _gangway_mesh: MeshInstance3D
var _lamp_a: MeshInstance3D
var _lamp_b: MeshInstance3D
var _npr = null

func setup(npr_pipeline) -> void:
	_npr = npr_pipeline
	_bridge_root = Node3D.new()
	_bridge_root.name = "SkyMastDockBridge"
	_bridge_root.visible = false
	add_child(_bridge_root)

	var timb_m := StandardMaterial3D.new()
	timb_m.albedo_color = Color("#734e35")
	timb_m.roughness = 0.86

	var brass_m := StandardMaterial3D.new()
	brass_m.albedo_color = Palette.BRASS_BRIGHT
	brass_m.roughness = 0.34
	brass_m.metallic = 0.65

	var glow_m := StandardMaterial3D.new()
	glow_m.albedo_color = Palette.AMBER_GLOW
	glow_m.emission_enabled = true
	glow_m.emission = Palette.AMBER_GLOW
	glow_m.emission_energy_multiplier = 2.0

	_gangway_mesh = MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(1.85, 0.24, 1.0)
	_gangway_mesh.mesh = gm
	_gangway_mesh.material_override = timb_m
	_bridge_root.add_child(_gangway_mesh)

	_hawser_mesh = MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.14
	hm.bottom_radius = 0.14
	hm.height = 1.0
	hm.radial_segments = 8
	_hawser_mesh.mesh = hm
	_hawser_mesh.material_override = brass_m
	_bridge_root.add_child(_hawser_mesh)

	_lamp_a = MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.45, 0.45, 0.45)
	_lamp_a.mesh = lm
	_lamp_a.material_override = glow_m
	_bridge_root.add_child(_lamp_a)

	_lamp_b = MeshInstance3D.new()
	_lamp_b.mesh = lm
	_lamp_b.material_override = glow_m
	_bridge_root.add_child(_lamp_b)

	if _npr != null:
		_npr.convert_subtree(_bridge_root)

func has_mast(bay_builder) -> bool:
	return bay_builder != null and bay_builder.count_with_tag("airship_mast") >= 1

func mast_pos(bay_builder) -> Vector3:
	if bay_builder == null:
		return Vector3.ZERO
	var arr: Array = bay_builder.pieces_with_tag("airship_mast")
	if arr.is_empty():
		return Vector3.ZERO
	return arr[0]["pos"] as Vector3

func target_dock_pos(bay_builder) -> Vector3:
	var mp := mast_pos(bay_builder)
	# Suspended cleanly 26 m above sea level (envelopes clear surf!) so 51 m dorsal flight deck
	# kisses the 48 m Mooring Spire boarding boom pointing straight North out First Light Channel!
	return mp + Vector3(0.0, 26.0, -96.0)

func near_mast(pos: Vector3, bay_builder, reach := 9.0) -> bool:
	if not has_mast(bay_builder):
		return false
	var mp := mast_pos(bay_builder)
	return Vector2(pos.x - mp.x, pos.z - mp.z).length() <= reach

func charter_payout(save) -> int:
	if save != null and "hangar_crane" in save.carrier_upgrades:
		return roundi(float(CHARTER_PAY) * 1.25)
	return CHARTER_PAY

func apply_refits(save, fortress) -> void:
	if save == null or fortress == null:
		return
	fortress.upgrade_broadsides = ("broadsides" in save.carrier_upgrades)
	fortress.upgrade_hangar_crane = ("hangar_crane" in save.carrier_upgrades)

func buy_carrier_refit(refit_id: String, save, fortress = null) -> Dictionary:
	if save == null or not REFIT_SPECS.has(refit_id):
		return {"ok": false, "reason": "Unknown carrier refit"}
	if dock_state != "docked":
		return {"ok": false, "reason": "Moor CSS Sovereign Dawn [1] at Mast first to install Flagship Refits"}
	var sp: Dictionary = REFIT_SPECS[refit_id]
	if refit_id in save.carrier_upgrades:
		return {"ok": false, "reason": "%s is already installed on CSS Sovereign Dawn" % str(sp["name"])}
	var cost: int = int(sp["cost_scrip"])
	if int(save.scrip) < cost:
		return {"ok": false, "reason": "Need %d scrip to install %s" % [cost, str(sp["name"])]}
	save.scrip -= cost
	save.carrier_upgrades.append(refit_id)
	apply_refits(save, fortress)
	return {"ok": true, "msg": "Refitted CSS Sovereign Dawn: %s (%s)!" % [str(sp["name"]), str(sp["summary"])]}

func sync_from_save(save, carrier, bay_builder, fortress = null) -> void:
	if save == null or carrier == null:
		return
	apply_refits(save, fortress)
	if save.sky_harbour_docked and has_mast(bay_builder):
		dock_state = "docked"
		carrier.external_control = true
		carrier.pos = target_dock_pos(bay_builder)
		carrier.yaw = 0.0
		carrier.speed = 0.0
		_update_bridge(carrier, bay_builder)
	else:
		dock_state = "patrol"
		save.sky_harbour_docked = false
		carrier.external_control = false
		if _bridge_root != null:
			_bridge_root.visible = false

func call_airship(carrier, bay_builder, save) -> Dictionary:
	if not has_mast(bay_builder):
		return {"ok": false, "reason": "Build Airship Mooring Mast [Tab -> Sky Mast] first"}
	if dock_state == "docked":
		return {"ok": false, "reason": "CSS Sovereign Dawn is already moored at First Light Mast"}
	if dock_state == "approaching":
		return {"ok": false, "reason": "CSS Sovereign Dawn is closing to mooring alignment"}
	if carrier == null:
		return {"ok": false, "reason": "Carrier unavailable"}
	_approach_from = carrier.pos
	_approach_yaw = carrier.yaw
	approach_t = 0.0
	dock_state = "approaching"
	carrier.helm_active = false
	carrier.external_control = true
	return {"ok": true, "msg": "Hailed CSS Sovereign Dawn — 310 m carrier descending to First Light Mast!"}

func release_airship(carrier, save) -> Dictionary:
	if dock_state == "patrol":
		return {"ok": false, "reason": "CSS Sovereign Dawn is already out on sky patrol"}
	dock_state = "patrol"
	if save != null:
		save.sky_harbour_docked = false
	if carrier != null:
		carrier.external_control = false
		carrier.target_alt = 265.0
		carrier.pos.y = maxf(carrier.pos.y, 65.0)
	if _bridge_root != null:
		_bridge_root.visible = false
	return {"ok": true, "msg": "Cast off hawsers! CSS Sovereign Dawn resuming 4-region sky patrol."}

func run_bulk_recipe(recipe_id: String, save) -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	if dock_state != "docked":
		return {"ok": false, "reason": "Moor CSS Sovereign Dawn [1] at Mast first to use Sky-Foundry"}
	for rec in BULK_RECIPES:
		if str(rec["id"]) != recipe_id:
			continue
		var ins: Dictionary = rec["in"]
		for k in ins:
			if int(save.resources.get(k, 0)) < int(ins[k]):
				return {"ok": false, "reason": "Need %d %s" % [int(ins[k]), str(k).capitalize().replace("_", " ")]}
		for k in ins:
			save.resources[k] = int(save.resources[k]) - int(ins[k])
		var out_d: Dictionary = rec["out"]
		var parts: Array[String] = []
		for ok_k in out_d:
			var amt := int(out_d[ok_k])
			save.resources[ok_k] = mini(99999, int(save.resources[ok_k]) + amt)
			parts.append("+%d %s" % [amt, str(ok_k).capitalize()])
		var sp := int(rec.get("spools", 0))
		if sp > 0:
			save.cable_spools = mini(999, int(save.cable_spools) + sp)
			parts.append("+%d Spools" % sp)
		return {"ok": true, "msg": "Sky-Foundry Refit complete: %s" % ", ".join(parts)}
	return {"ok": false, "reason": "Unknown workshop refit"}

func start_charter(save) -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	if dock_state != "docked":
		return {"ok": false, "reason": "Moor CSS Sovereign Dawn [1] first to dispatch Bulk Charter"}
	if charter_active:
		return {"ok": false, "reason": "Bulk Archipelago Charter already underway"}
	for k in CHARTER_COST:
		if int(save.resources.get(k, 0)) < int(CHARTER_COST[k]):
			return {"ok": false, "reason": "Need 1 Caldera Silk + 1 Volcanic Ore for Bulk Charter"}
	for k in CHARTER_COST:
		save.resources[k] = int(save.resources[k]) - int(CHARTER_COST[k])
	charter_active = true
	charter_progress = 0.0
	var pay: int = charter_payout(save)
	return {"ok": true, "msg": "Launched Bulk Airship Charter (+%d scrip market settlement in %.0fs)!" % [pay, CHARTER_DURATION]}

func _place_span(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var dir := b - a
	var length := dir.length()
	if length < 0.05:
		mi.visible = false
		return
	mi.visible = true
	mi.position = (a + b) * 0.5
	var fwd := dir / length
	var right := fwd.cross(Vector3.UP).normalized()
	if right.length_squared() < 0.01:
		right = Vector3.RIGHT
	var up := right.cross(fwd).normalized()
	mi.basis = Basis(right, up, fwd)
	mi.scale = Vector3(1.0, 1.0, length)

func _place_cyl_span(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var dir := b - a
	var length := dir.length()
	if length < 0.05:
		mi.visible = false
		return
	mi.visible = true
	mi.position = (a + b) * 0.5
	var up := dir / length
	var ref := Vector3.FORWARD if absf(up.dot(Vector3.UP)) > 0.9 else Vector3.UP
	var right := up.cross(ref).normalized()
	var fwd := right.cross(up).normalized()
	mi.basis = Basis(right, up, fwd)
	mi.scale = Vector3(1.0, length, 1.0)

func _update_bridge(carrier, bay_builder) -> void:
	if _bridge_root == null:
		return
	if dock_state != "docked" or not has_mast(bay_builder) or carrier == null:
		_bridge_root.visible = false
		return
	_bridge_root.visible = true
	var mast_deck := mast_pos(bay_builder) + Vector3(0.0, 48.0, -3.5)
	var carrier_stern: Vector3 = carrier.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y, Leviathan.DECK_HALF_LEN - 2.0))
	_place_span(_gangway_mesh, mast_deck, carrier_stern)
	_place_cyl_span(_hawser_mesh, mast_deck + Vector3(0.0, 1.2, 0.0), carrier.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y - 1.5, Leviathan.DECK_HALF_LEN + 2.0)))
	if _lamp_a != null:
		_lamp_a.position = mast_deck + Vector3(0.0, 1.1, 0.0)
	if _lamp_b != null:
		_lamp_b.position = carrier_stern + Vector3(0.0, 1.2, 0.0)

func step(dt: float, clock: float, save, carrier, bay_builder) -> void:
	last_event_msg = ""
	if not has_mast(bay_builder):
		if dock_state != "patrol":
			release_airship(carrier, save)
		return
	if dock_state == "approaching" and carrier != null:
		approach_t = minf(1.0, approach_t + dt / APPROACH_DURATION)
		var s := approach_t * approach_t * (3.0 - 2.0 * approach_t)
		var dst := target_dock_pos(bay_builder)
		carrier.external_control = true
		carrier.pos = _approach_from.lerp(dst, s)
		carrier.yaw = wrapf(_approach_yaw + wrapf(0.0 - _approach_yaw, -PI, PI) * s, -PI, PI)
		carrier.speed = 0.0
		if approach_t >= 1.0:
			dock_state = "docked"
			if save != null:
				save.sky_harbour_docked = true
			_update_bridge(carrier, bay_builder)
			last_event_msg = "CSS Sovereign Dawn moored fast at First Light Mast! [K] Workshop, Charter & Board Deck [5]."
	elif dock_state == "docked" and carrier != null:
		var dst := target_dock_pos(bay_builder)
		carrier.external_control = true
		carrier.pos = dst + Vector3(0.0, sin(clock * 0.9) * 0.14, 0.0)
		carrier.yaw = 0.0
		_update_bridge(carrier, bay_builder)

	if charter_active:
		charter_progress += dt / CHARTER_DURATION
		if charter_progress >= 1.0:
			charter_active = false
			charter_progress = 0.0
			charters_completed += 1
			var pay: int = charter_payout(save)
			if save != null:
				save.scrip += pay
				save.trade_income += pay
				save.record_receipt("sky_harbour", "CSS Sovereign Dawn", {"caldera_silk": 1, "volcanic_ore": 1}, pay, clock)
			last_event_msg = "Bulk Sky Charter Settled: +%d scrip (%d completed)!" % [pay, charters_completed]
