extends Node3D
## Living Archipelago · Sprint 08 · A workshop over the bay (Tier 5 Sky Harbour).
## Replaces P10 instant workshop/charter with:
##   - Earned Kiln mast plans & bill (4 planks, 3 fittings, 3 brass, 1 silk)
##   - Grounded Mast Transfer Pad (mast_ground_transfer_pad.glb, cap 4, BayLogistics source)
##   - Animated 48 m vertical Mast Cargo Lift with pad-full & wind-hold backpressure
##   - Finite onboard Sky-Workshop stores aboard CSS Sovereign Dawn (airship_deck_workshop.glb)
##   - Named funded Archipelago Bulk Buyers with visible bulk_buyer_barge.glb, real loading,
##     transit, handoff, bounded shift budgets, operating fee & itemized trade_receipts
##   - Multi-berth switching (First Light Mast / Kiln Crown High-Rim Mast / Port Orlov Berth)
##   - Wind Hold (SkyClock.squall_level > 0.35) & measured low-volume tender comparison

const WorldSign = preload("res://game/rendering/world_sign.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const Leviathan = preload("res://game/leviathan_carrier.gd")
const Palette = preload("res://game/palette.gd")
const BayArchipelagoGrowth = preload("res://game/bay/bay_archipelago_growth.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const SkyClock = preload("res://game/sky_clock.gd")
const Region = preload("res://game/region.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const FrontierContent = preload("res://game/frontier/frontier_content.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")
const LanternmouthController = preload("res://game/lanternmouth/lanternmouth_controller.gd")

const APPROACH_DURATION := 3.5
const WORKSHOP_CYCLE_S := 2.0
const LIFT_CYCLE_S := 1.2
const CONTRACT_LOAD_S := 2.4
const CONTRACT_TRANSIT_S := 3.6
const CONTRACT_HANDOFF_S := 1.0
const PAD_CAP := 4
const PAD_HALF_X := 1.77
const PAD_HALF_Z := 1.49
const PAD_SCALE := Vector3(0.65, 0.86, 0.65)
const SQUALL_HOLD_THRESHOLD := 0.35
const AIRSHIP_DISPATCH_FEE := 10  ## Cash fallback if 0 sealed fuel drums available
const HOISTABLE_MATS := ["volcanic_ore", "caldera_silk", "scrap", "planks", "fittings", "driftwood", "rope", "ingot_metal", "gears", "shafts", "reinforced_cable", "brass"]

static func is_frontier_berth(berth_id: String) -> bool:
	return berth_id.begins_with("frontier:")

static func frontier_chunk_from_berth(berth_id: String) -> String:
	return berth_id.trim_prefix("frontier:") if berth_id.begins_with("frontier:") else ""

static func frontier_berth_id(chunk_id: String) -> String:
	return "frontier:" + chunk_id

const BERTHS := {
	"first_light": {
		"id": "first_light",
		"name": "First Light Bay Mast",
		"chapter_method": "first_light_mast",
		"fixed_mast_pos": Vector3.ZERO,  # Uses player-built airship_mast piece
		"dock_offset": Vector3(0.0, 26.0, -96.0),
		"dock_yaw": 0.0,
		"barge_offset": Vector3(-35.0, 0.0, -26.0),
	},
	"kiln_crown": {
		"id": "kiln_crown",
		"name": "Kiln Crown High-Rim Mast",
		"chapter_method": "kiln_crown_mast",
		"fixed_mast_pos": Vector3(1248.0, 112.6, -542.0),  # Walkable north brow of Kiln Crown Airfield (inside precinct z >= -545, north of runway!)
		"dock_offset": Vector3(0.0, 26.0, -96.0),
		"dock_yaw": 0.0,
		"barge_offset": Vector3(-30.0, -112.4, 240.0),  # Moored in Kiln deep bay below rim
	},
	"orlov_berth": {
		"id": "orlov_berth",
		"name": "Port Orlov Admiralty Mast",
		"chapter_method": "orlov_berth",
		"fixed_mast_pos": Region.ORLOV_MAST,  # Anchored directly to Port Orlov's authored Crown Mast!
		"dock_offset": Vector3(0.0, 26.0, -96.0),
		"dock_yaw": 0.0,
		"barge_offset": Vector3(28.0, -Region.ORLOV_MAST.y + 0.2, 72.0),
	},
}

const BERTH_ORDER := ["first_light", "kiln_crown", "orlov_berth"]

const BULK_RECIPES := [
	{
		"id": "sky_smelt_bulk",
		"label": "Sky-Foundry Refit (2 Volcanic Ore + 1 Scrap -> +4 Fittings + 3 Planks via Mast Lift)",
		"in": {"volcanic_ore": 2, "scrap": 1},
		"out": {"fittings": 4, "planks": 3},
		"spools": 0,
	},
	{
		"id": "sky_rig_bulk",
		"label": "Spin High-Alt Cordage (2 Caldera Silk -> +2 Rope + 4 Cable Spools via Mast Lift)",
		"in": {"caldera_silk": 2},
		"out": {"rope": 2},
		"spools": 4,
	},
]

const BULK_BUYERS := [
	{
		"id": "orlov_factor",
		"name": "Factor Ilyana (Port Orlov Bulk Barge)",
		"short": "Factor Ilyana · Orlov",
		"items": {"caldera_silk": 1, "volcanic_ore": 1},
		"base_pay": 65,
		"shift_budget": 195,
		"lot_label": "1 Silk + 1 Ore",
	},
	{
		"id": "kiln_syndicate",
		"name": "Founder Ada (Kiln Bulk Syndicate)",
		"short": "Founder Ada · Kiln",
		"items": {"planks": 2, "fittings": 2},
		"base_pay": 68,
		"shift_budget": 170,
		"lot_label": "2 Planks + 2 Fittings",
	},
	{
		"id": "bellwater_factor",
		"name": "Harbourmaster Taro (Bellwater Barge)",
		"short": "Harbourmaster Taro · Bellwater",
		"items": {"driftwood": 4, "rope": 2},
		"base_pay": 52,
		"shift_budget": 130,
		"lot_label": "4 Driftwood + 2 Rope",
	},
]

const REFIT_SPECS := {
	"broadsides": {
		"name": "Brass Broadside Capacitors",
		"cost_scrip": 45,
		"summary": "40% faster broadside reload & 65 dmg x 6 shells",
	},
	"hangar_crane": {
		"name": "Port Hangar Gantry Crane",
		"cost_scrip": 55,
		"summary": "+25% Bulk Buyer Contract payout & +2 Ironhook vault salvage",
	},
}

var dock_state := "patrol"  ## "patrol" | "approaching" | "docked" | "wind_hold"
var approach_t := 0.0
var _approach_from := Vector3.ZERO
var _approach_yaw := 0.0

var charter_active := false
var charter_progress := 0.0
var charters_completed := 0
var last_event_msg := ""
var pad_changed_flag := false

var _bridge_root: Node3D
var _hawser_mesh: MeshInstance3D
var _gangway_mesh: MeshInstance3D
var _lamp_a: MeshInstance3D
var _lamp_b: MeshInstance3D
var _pad_root: Node3D
var _pad_crate_nodes: Array[MeshInstance3D] = []
var _pad_label: Label3D
var _lift_car_root: Node3D
var _lift_crate_mesh: MeshInstance3D
var _lift_lamp_mat: StandardMaterial3D
var _barge_root: Node3D
var _barge_label: Label3D
var _remote_mast_root: Node3D
var _npr = null

static func buyer_spec(buyer_id: String) -> Dictionary:
	for b in BULK_BUYERS:
		if str(b["id"]) == buyer_id:
			return b
	return BULK_BUYERS[0]

static func is_wind_held(clock: float) -> bool:
	return SkyClock.squall_level(clock) > SQUALL_HOLD_THRESHOLD

static func ensure_state(save) -> Dictionary:
	if save == null:
		return {}
	if not (save.sky_harbour_state is Dictionary):
		save.sky_harbour_state = {}
	var st: Dictionary = save.sky_harbour_state
	var cur_bid := str(st.get("berth_id", "first_light"))
	var valid_bid: bool = (cur_bid in BERTH_ORDER) or (is_frontier_berth(cur_bid) and (frontier_chunk_from_berth(cur_bid) in save.frontier_claims))
	if not st.has("berth_id") or not valid_bid:
		st["berth_id"] = "first_light"
	if not st.has("dock_state"):
		st["dock_state"] = "docked" if bool(save.sky_harbour_docked) else "patrol"
	if not st.has("approach_t"):
		st["approach_t"] = 1.0 if str(st["dock_state"]) == "docked" else 0.0
	if not st.has("onboard_stores") or not (st["onboard_stores"] is Dictionary):
		st["onboard_stores"] = {}
	if not st.has("workshop_job") or not (st["workshop_job"] is Dictionary):
		st["workshop_job"] = {"active": false, "recipe_id": "", "progress": 0.0, "outputs": [], "spools": 0, "op_id": ""}
	if not st.has("lift_out_queue") or not (st["lift_out_queue"] is Array):
		st["lift_out_queue"] = []
	if not st.has("lift_in_transit") or not (st["lift_in_transit"] is Dictionary):
		st["lift_in_transit"] = {"active": false, "mat": "", "progress": 0.0, "held_reason": "", "spools": 0}
	if not st.has("pad_crates") or not (st["pad_crates"] is Array):
		st["pad_crates"] = []
	if not st.has("pad_blocked"):
		st["pad_blocked"] = false
	if not st.has("pending_spools"):
		st["pending_spools"] = 0
	if not st.has("bulk_buyers") or not (st["bulk_buyers"] is Dictionary):
		st["bulk_buyers"] = {}
	var bb: Dictionary = st["bulk_buyers"]
	for bspec in BULK_BUYERS:
		var bid := str(bspec["id"])
		if not bb.has(bid) or not (bb[bid] is Dictionary):
			bb[bid] = {"budget": int(bspec["shift_budget"]), "lots_bought": 0}
	if not st.has("active_contract") or not (st["active_contract"] is Dictionary):
		st["active_contract"] = {
			"active": false, "buyer_id": "", "buyer_name": "", "stage": "idle", "progress": 0.0,
			"items": {}, "taken_onboard": {}, "gross": 0, "dispatch_fee": 0, "paid_with_drum": false, "op_id": "",
			"berth_id": str(st["berth_id"]), "wind_held": false, "shift_index": int(save.shift_index),
		}
	if not st.has("charters_completed"):
		st["charters_completed"] = 0
	if not st.has("last_shift_restocked"):
		st["last_shift_restocked"] = int(save.shift_index)
	if not st.has("selected_buyer_id") or not str(st["selected_buyer_id"]) in ["orlov_factor", "kiln_syndicate", "bellwater_factor"]:
		st["selected_buyer_id"] = "orlov_factor"
	return st

static func restock_shift_buyers(save) -> void:
	## Called ONLY on real 6-minute shift rollover — reopening [K] NEVER replenishes buyer budgets!
	if save == null:
		return
	var st := ensure_state(save)
	if int(st.get("last_shift_restocked", 0)) >= int(save.shift_index):
		return
	st["last_shift_restocked"] = int(save.shift_index)
	var bb: Dictionary = st["bulk_buyers"]
	for bspec in BULK_BUYERS:
		var bid := str(bspec["id"])
		var b_ent: Dictionary = bb.get(bid, {"budget": 0, "lots_bought": 0})
		b_ent["budget"] = int(bspec["shift_budget"])
		bb[bid] = b_ent

static func pop_pad_crate(save) -> String:
	## Called by BayLogistics when a cableway rigged to mast_pad:first_light pulls a physical crate into the yard.
	if save == null:
		return ""
	var st := ensure_state(save)
	var pad: Array = st["pad_crates"]
	if pad.is_empty():
		return ""
	var mat := str(pad.pop_front())
	if pad.size() < PAD_CAP:
		st["pad_blocked"] = false
	return mat

static func pad_crate_count(save) -> int:
	if save == null:
		return 0
	var st := ensure_state(save)
	return (st["pad_crates"] as Array).size()

static func receive_onboard_supply(res_id: String, amount: int, save) -> int:
	## Receives finite cargo (e.g. from an Outpost -> Airship Mast aerial cableway) into Sovereign Dawn's onboard workshop stores!
	if save == null or amount <= 0 or not save.resources.has(res_id):
		return 0
	var st := ensure_state(save)
	var stores: Dictionary = st["onboard_stores"]
	stores[res_id] = mini(999, int(stores.get(res_id, 0)) + amount)
	return int(stores[res_id])

static func total_workshop_and_lift_units(save, res_id: String) -> int:
	## Conservation audit helper: sums onboard_stores + in-progress workshop outputs + lift_out_queue + lift_in_transit + pad_crates.
	if save == null:
		return 0
	var st := ensure_state(save)
	var total := int((st["onboard_stores"] as Dictionary).get(res_id, 0))
	var job: Dictionary = st["workshop_job"]
	if bool(job.get("active", false)):
		for jm in (job.get("outputs", []) as Array):
			if str(jm) == res_id:
				total += 1
	for qm in (st["lift_out_queue"] as Array):
		if str(qm) == res_id:
			total += 1
	var lit: Dictionary = st["lift_in_transit"]
	if bool(lit.get("active", false)) and str(lit.get("mat", "")) == res_id:
		total += 1
	for pm in (st["pad_crates"] as Array):
		if str(pm) == res_id:
			total += 1
	return total

static func onboard_stores_summary(save) -> String:
	if save == null:
		return "Empty"
	var st := ensure_state(save)
	var stores: Dictionary = st["onboard_stores"]
	var parts: PackedStringArray = []
	for k in HOISTABLE_MATS:
		var q := int(stores.get(k, 0))
		if q > 0:
			var short_k := "Ore" if k == "volcanic_ore" else ("Silk" if k == "caldera_silk" else str(k).capitalize())
			parts.append("%d %s" % [q, short_k])
	for k in stores:
		if not str(k) in HOISTABLE_MATS and int(stores[k]) > 0:
			parts.append("%d %s" % [int(stores[k]), str(k).capitalize().replace("_", " ")])
	return ", ".join(parts) if not parts.is_empty() else "Empty"

static func compare_low_volume_route(save, clock: float) -> Dictionary:
	## Exact model derived from live simulation constants (APPROACH + LOAD + TRANSIT + HANDOFF vs Harbour Skiff SURGE 12.2 m/s)
	## on a 1-lot 105 m sheltered cove transfer (20 scrip gross): late Harbour Skiff beats firing up the 310 m Airship!
	var squall := is_wind_held(clock)
	var gross := 20
	var tender_fee := 0
	var tender_time_s := 105.0 / 12.2
	var tender_net := gross - tender_fee
	var airship_fee := AIRSHIP_DISPATCH_FEE
	var airship_time_s := (APPROACH_DURATION + CONTRACT_LOAD_S + CONTRACT_TRANSIT_S + CONTRACT_HANDOFF_S) + (45.0 if squall else 0.0)
	var airship_net := gross - airship_fee
	return {
		"route": "Sheltered Coastal 1-Lot (105 m · 20 scrip gross)",
		"squall_active": squall,
		"tender_cost": tender_fee,
		"tender_time_s": tender_time_s,
		"tender_net": tender_net,
		"tender_scrip_per_min": float(tender_net) * 60.0 / tender_time_s,
		"airship_cost": airship_fee,
		"airship_time_s": airship_time_s,
		"airship_net": airship_net,
		"airship_scrip_per_min": float(airship_net) * 60.0 / airship_time_s,
		"airship_wind_blocked": squall,
		"tender_wins": tender_net > airship_net and tender_time_s < airship_time_s,
	}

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

	var crate_m := StandardMaterial3D.new()
	crate_m.albedo_color = Color("#b8864e")
	crate_m.roughness = 0.84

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

	# 2. Sprint 08 · Physical Mast Ground Transfer Pad (mast_ground_transfer_pad.glb + 4 live stacked crate meshes)
	_pad_root = Node3D.new()
	_pad_root.name = "MastGroundTransferPad"
	_pad_root.visible = false
	add_child(_pad_root)
	var pad_glb := KitVisuals.build_hero_prop("mast_ground_transfer_pad")
	if pad_glb == null:
		pad_glb = Node3D.new()
		var fb := MeshInstance3D.new()
		var fbm := BoxMesh.new()
		fbm.size = Vector3(5.2, 0.30, 4.2)
		fb.mesh = fbm
		fb.material_override = timb_m
		fb.position = Vector3(0.0, 0.15, 0.0)
		pad_glb.add_child(fb)
	pad_glb.name = "MastGroundTransferPadGLB"
	pad_glb.scale = PAD_SCALE
	_pad_root.add_child(pad_glb)
	_pad_crate_nodes.clear()
	var slot_offsets := [
		Vector3(-0.82, 0.56, -0.64),
		Vector3(0.82, 0.56, -0.64),
		Vector3(-0.82, 0.56, 0.64),
		Vector3(0.82, 0.56, 0.64),
	]
	var cm := BoxMesh.new()
	cm.size = Vector3(0.76, 0.60, 0.76)
	for off in slot_offsets:
		var cmi := MeshInstance3D.new()
		cmi.mesh = cm
		cmi.material_override = crate_m
		cmi.position = off as Vector3
		cmi.visible = false
		_pad_root.add_child(cmi)
		_pad_crate_nodes.append(cmi)
	_pad_label = WorldSign.new()
	_pad_label.name = "MastPadSign"
	_pad_label.text = "MAST GROUND PAD · 0/4"
	_pad_label.font_size = 24
	_pad_label.pixel_size = 0.010
	_pad_label.outline_size = 8
	_pad_label.outline_modulate = Color("#12191c")
	_pad_label.modulate = Color("#ffe394")
	_pad_label.position = Vector3(0.0, 3.85, 0.0)
	_pad_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_pad_root.add_child(_pad_label)

	# 3. Sprint 08 · Animated Vertical Mast Cargo Hoist Cage riding the 48 m Mooring Mast spire
	_lift_car_root = Node3D.new()
	_lift_car_root.name = "MastCargoLiftCage"
	_lift_car_root.visible = false
	add_child(_lift_car_root)
	var cage_base := MeshInstance3D.new()
	var cbm := BoxMesh.new()
	cbm.size = Vector3(1.8, 0.18, 1.8)
	cage_base.mesh = cbm
	cage_base.material_override = brass_m
	_lift_car_root.add_child(cage_base)
	_lift_crate_mesh = MeshInstance3D.new()
	_lift_crate_mesh.mesh = cm
	_lift_crate_mesh.material_override = crate_m
	_lift_crate_mesh.position = Vector3(0.0, 0.46, 0.0)
	_lift_car_root.add_child(_lift_crate_mesh)
	var cage_lamp := MeshInstance3D.new()
	cage_lamp.mesh = lm
	_lift_lamp_mat = glow_m.duplicate() as StandardMaterial3D
	cage_lamp.material_override = _lift_lamp_mat
	cage_lamp.position = Vector3(0.0, 1.25, 0.0)
	_lift_car_root.add_child(cage_lamp)

	# 4. Sprint 08 · Named Funded Bulk Buyer Freight Barge (bulk_buyer_barge.glb)
	_barge_root = Node3D.new()
	_barge_root.name = "BulkBuyerBarge"
	_barge_root.visible = false
	add_child(_barge_root)
	var barge_glb := KitVisuals.build_hero_prop("bulk_buyer_barge")
	if barge_glb == null:
		barge_glb = Node3D.new()
		var bb := MeshInstance3D.new()
		var bbm := BoxMesh.new()
		bbm.size = Vector3(5.6, 1.8, 13.0)
		bb.mesh = bbm
		bb.material_override = timb_m
		bb.position = Vector3(0.0, 0.9, 0.0)
		barge_glb.add_child(bb)
	barge_glb.name = "BulkBuyerBargeGLB"
	_barge_root.add_child(barge_glb)
	_barge_label = WorldSign.new()
	_barge_label.name = "BulkBuyerSign"
	_barge_label.text = "BULK BUYER BARGE"
	_barge_label.font_size = 28
	_barge_label.pixel_size = 0.015
	_barge_label.outline_size = 8
	_barge_label.outline_modulate = Color("#12191c")
	_barge_label.modulate = Color("#ffe394")
	_barge_label.position = Vector3(0.0, 7.45, 0.0)
	_barge_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_barge_root.add_child(_barge_label)

	# 5. Sprint 08 · Physical Remote Mooring Mast for Kiln Crown High-Rim Berth!
	_remote_mast_root = Node3D.new()
	_remote_mast_root.name = "KilnCrownRemoteMast"
	_remote_mast_root.visible = false
	add_child(_remote_mast_root)
	var rm_glb := KitVisuals.build_hero_prop("airship_mast")
	if rm_glb != null:
		rm_glb.name = "KilnCrownMastGLB"
		_remote_mast_root.add_child(rm_glb)
	else:
		var rmp := MeshInstance3D.new()
		var rmm := CylinderMesh.new()
		rmm.top_radius = 1.1
		rmm.bottom_radius = 2.0
		rmm.height = 48.0
		rmp.mesh = rmm
		rmp.material_override = brass_m
		rmp.position = Vector3(0.0, 24.0, 0.0)
		_remote_mast_root.add_child(rmp)

	if _npr != null:
		_npr.convert_subtree(_bridge_root)
		_npr.convert_subtree(_pad_root)
		_npr.convert_subtree(_lift_car_root)
		_npr.convert_subtree(_barge_root)
		_npr.convert_subtree(_remote_mast_root)

func has_mast(bay_builder) -> bool:
	return bay_builder != null and bay_builder.count_with_tag("airship_mast") >= 1

func active_berth_id(save) -> String:
	if save == null:
		return "first_light"
	return str(ensure_state(save).get("berth_id", "first_light"))

func first_light_mast_pos(bay_builder) -> Vector3:
	if bay_builder == null:
		return Vector3.ZERO
	for p in bay_builder.pieces_with_tag("airship_mast"):
		var pos: Vector3 = p["pos"] as Vector3
		if Vector2(pos.x, pos.z).length() < 4000.0:
			return pos
	return Vector3.ZERO

func frontier_mast_pos(chunk_id: String, bay_builder) -> Vector3:
	if bay_builder == null or chunk_id.is_empty():
		return Vector3.ZERO
	for p in bay_builder.pieces_with_tag("airship_mast"):
		var pos: Vector3 = p["pos"] as Vector3
		if FrontierContent.piece_matches_frontier_chunk(pos, chunk_id):
			return pos
	return Vector3.ZERO

func frontier_berths(save, bay_builder) -> Array[String]:
	var out: Array[String] = []
	if save == null or bay_builder == null or not (save.frontier_claims is Array):
		return out
	var cids: Array[String] = []
	for raw_cid in save.frontier_claims:
		var cid := str(raw_cid)
		if not cid.is_empty() and not (cid in cids) and frontier_mast_pos(cid, bay_builder) != Vector3.ZERO:
			cids.append(cid)
	cids.sort()
	for cid in cids:
		out.append(frontier_berth_id(cid))
	return out

func all_berth_order(save, bay_builder) -> Array[String]:
	var out: Array[String] = []
	if first_light_mast_pos(bay_builder) != Vector3.ZERO:
		for b in BERTH_ORDER:
			out.append(str(b))
	else:
		for fb in frontier_berths(save, bay_builder):
			out.append(fb)
		if out.is_empty():
			out.append("first_light")
		return out
	for fb in frontier_berths(save, bay_builder):
		out.append(fb)
	return out

func berth_info(berth_id: String, bay_builder = null, save = null) -> Dictionary:
	if BERTHS.has(berth_id):
		var d: Dictionary = (BERTHS[berth_id] as Dictionary).duplicate()
		d["is_frontier"] = false
		return d
	if is_frontier_berth(berth_id):
		var cid := frontier_chunk_from_berth(berth_id)
		var fspec := BayEngineering.build_frontier_site_spec(cid)
		var mp := frontier_mast_pos(cid, bay_builder)
		if mp == Vector3.ZERO and not fspec.is_empty():
			mp = fspec["dock_pos"] as Vector3
		var lvl := 0
		if save != null and save.frontier_state is Dictionary:
			var sets: Dictionary = (save.frontier_state as Dictionary).get("settlements", {}) as Dictionary
			if sets.has(cid):
				lvl = clampi(int((sets[cid] as Dictionary).get("level", 0)), 0, 3)
		var sea_dir := Vector3(0.0, 0.0, -1.0)
		var dock_y_off := 32.0
		var b_title := "%s Frontier Sky-Mast (Lv %d)" % [str(fspec.get("short", cid)), lvl]
		if cid == LanternmouthTerrain.CHUNK_ID:
			# Relief-verified 22-deg ESE tangent open-water heading over Lantern Basin / Narrows (+10.8 m keel clearance from ANY shore mast, barge at -1.20 m!)
			sea_dir = Vector3(0.927, 0.0, 0.375).normalized()
			dock_y_off = 36.0
			b_title = "Lanternmouth Basin Sky-Mast (Lv %d)" % lvl
		elif not fspec.is_empty():
			var d_p: Vector3 = fspec.get("dock_pos", mp) as Vector3
			var c_p: Vector3 = fspec.get("crown_pos", d_p + Vector3(0.0, 24.0, 60.0)) as Vector3
			var raw_s := Vector3(d_p.x - c_p.x, 0.0, d_p.z - c_p.z)
			if raw_s.length_squared() > 0.25:
				sea_dir = raw_s.normalized()
		# Moor CSS Sovereign Dawn TANGENT (parallel to coastline) 76 m seaward over open ocean
		# so zero part of its 310 m hull/tail fins can ever cross inland or clip Frontier cliffs!
		# Right-hand tangent: forward = side_dir -> carrier.right() == +sea_dir (port deck faces the mast).
		var side_dir := Vector3(sea_dir.z, 0.0, -sea_dir.x)
		var fr_yaw := atan2(side_dir.x, -side_dir.z)
		return {
			"id": berth_id,
			"name": b_title,
			"chapter_method": "frontier_mast",
			"fixed_mast_pos": mp,
			"dock_offset": sea_dir * 76.0 + Vector3(0.0, dock_y_off, 0.0),
			"dock_yaw": fr_yaw,
			"sea_dir": sea_dir,
			"side_dir": side_dir,
			"barge_offset": sea_dir * 38.0 + side_dir * 26.0 + Vector3(0.0, -mp.y + 0.18, 0.0),
			"is_frontier": true,
			"chunk_id": cid,
			"site_id": BayEngineering.frontier_site_id(cid),
			"level": lvl,
		}
	return (BERTHS["first_light"] as Dictionary).duplicate()

func resolve_valid_berth(save, bay_builder) -> String:
	if save == null:
		return "first_light"
	var st := ensure_state(save)
	var ac_fb: Dictionary = st.get("active_contract", {}) as Dictionary
	if not bool(ac_fb.get("active", false)):
		var ac_bid := str(ac_fb.get("berth_id", "first_light"))
		if is_frontier_berth(ac_bid):
			var ac_cid := frontier_chunk_from_berth(ac_bid)
			if not (ac_cid in save.frontier_claims) or frontier_mast_pos(ac_cid, bay_builder) == Vector3.ZERO:
				ac_fb["berth_id"] = "first_light"
	var bid := str(st.get("berth_id", "first_light"))
	if is_frontier_berth(bid):
		var cid := frontier_chunk_from_berth(bid)
		if (cid in save.frontier_claims) and frontier_mast_pos(cid, bay_builder) != Vector3.ZERO:
			return bid
		var fb_list := frontier_berths(save, bay_builder)
		var fallback := "first_light" if first_light_mast_pos(bay_builder) != Vector3.ZERO else (fb_list[0] if not fb_list.is_empty() else "first_light")
		st["berth_id"] = fallback
		if not bool(ac_fb.get("active", false)) and str(ac_fb.get("berth_id", "")) == bid:
			ac_fb["berth_id"] = fallback
		return fallback
	if bid == "first_light" and first_light_mast_pos(bay_builder) == Vector3.ZERO:
		var fb_list2 := frontier_berths(save, bay_builder)
		if not fb_list2.is_empty():
			st["berth_id"] = fb_list2[0]
			return fb_list2[0]
	return bid

func mast_pos(bay_builder, save = null) -> Vector3:
	var bid := active_berth_id(save)
	if is_frontier_berth(bid):
		return frontier_mast_pos(frontier_chunk_from_berth(bid), bay_builder)
	if bid != "first_light" and BERTHS.has(bid):
		return BERTHS[bid]["fixed_mast_pos"] as Vector3
	return first_light_mast_pos(bay_builder)

func _pad_point_floor_y(pt: Vector3, ref_y: float, bay_builder) -> float:
	var fy := FirstLightBay.walkable_floor_near(pt, ref_y, false)
	if bay_builder != null and bay_builder.has_method("walkable_floor_at"):
		var bfy: float = bay_builder.walkable_floor_at(pt, ref_y)
		if bfy > -100.0 and (fy < -100.0 or absf(bfy - ref_y) < absf(fy - ref_y)):
			fy = bfy
	return fy

func _pad_footprint_supported(cand: Vector3, mp: Vector3, bay_builder) -> bool:
	# Reject Wharf T-Head East Loading Edge / Tier-2 flagpole (lx > 5.0) and West Sea Ladder edge (lx < -6.35)!
	var lp := cand - FirstLightBay.CENTER
	if lp.z >= 4.0 and lp.z <= 14.5:
		if lp.x + PAD_HALF_X > 5.15 or lp.x - PAD_HALF_X < -6.35:
			return false
		# Keep clear of the airship_mast's own 5.6 m footprint if centered on T-Head
		var mlp := mp - FirstLightBay.CENTER
		if absf(lp.x - mlp.x) < 2.2 and absf(lp.z - mlp.z) < 3.0:
			return false
	# Verify center AND all 4 corners of mast_ground_transfer_pad sit on solid dry floor (0.00 m water overhang!)
	for co in [
		Vector3.ZERO,
		Vector3(-PAD_HALF_X, 0.0, -PAD_HALF_Z),
		Vector3(PAD_HALF_X, 0.0, -PAD_HALF_Z),
		Vector3(-PAD_HALF_X, 0.0, PAD_HALF_Z),
		Vector3(PAD_HALF_X, 0.0, PAD_HALF_Z),
	]:
		var pt: Vector3 = cand + (co as Vector3)
		var fy := _pad_point_floor_y(pt, mp.y, bay_builder)
		if fy < 0.40 or absf(fy - mp.y) > 0.65:
			return false
	return true

func first_light_pad_pos(bay_builder) -> Vector3:
	## Always anchored to First Light's built Airship Mooring Mast (never relocates when Sovereign Dawn shifts among inner berths!).
	var mp := first_light_mast_pos(bay_builder)
	if mp == Vector3.ZERO:
		return Vector3.ZERO
	for off in [
		Vector3(-4.4, 0.0, 4.9),
		Vector3(4.8, 0.0, 2.4),
		Vector3(-4.8, 0.0, 2.4),
		Vector3(0.0, 0.0, 5.2),
		Vector3(4.8, 0.0, -2.4),
		Vector3(-4.8, 0.0, -2.4),
		Vector3(-4.2, 0.0, 3.8),
	]:
		var cand: Vector3 = mp + (off as Vector3)
		if _pad_footprint_supported(cand, mp, bay_builder):
			var fy := _pad_point_floor_y(cand, mp.y, bay_builder)
			return Vector3(cand.x, fy, cand.z)
	return mp + Vector3(-4.4, 0.0, 4.9)

func frontier_pad_pos(chunk_id: String, bay_builder) -> Vector3:
	var mp := frontier_mast_pos(chunk_id, bay_builder)
	if mp == Vector3.ZERO:
		return Vector3.ZERO
	if chunk_id == LanternmouthTerrain.CHUNK_ID:
		for off in [Vector3(-4.2, 0.0, 4.2), Vector3(4.2, 0.0, 3.6), Vector3(-4.2, 0.0, -3.6), Vector3(0.0, 0.0, 4.8)]:
			var cand: Vector3 = mp + (off as Vector3)
			var bfy: float = bay_builder.walkable_floor_at(cand, mp.y) if (bay_builder != null and bay_builder.has_method("walkable_floor_at")) else -1000.0
			if bfy > 0.4 and absf(bfy - mp.y) <= 1.2:
				return Vector3(cand.x, bfy, cand.z)
			var lgy := LanternmouthTerrain.raw_floor_at(cand)
			if lgy >= 0.45 and LanternmouthTerrain.normal_at(cand).y >= 0.78 and absf(lgy - mp.y) <= 2.2:
				return Vector3(cand.x, lgy, cand.z)
		var gy0 := maxf(0.55, LanternmouthTerrain.raw_floor_at(mp + Vector3(-4.2, 0.0, 4.2)))
		return Vector3(mp.x - 4.2, gy0, mp.z + 4.2)
	return mp + Vector3(-4.2, 0.0, 4.2)

func ground_pad_pos(bay_builder, save = null) -> Vector3:
	if save != null:
		var bid := active_berth_id(save)
		if is_frontier_berth(bid):
			var fp := frontier_pad_pos(frontier_chunk_from_berth(bid), bay_builder)
			if fp != Vector3.ZERO:
				return fp
	return first_light_pad_pos(bay_builder)

func target_dock_pos(bay_builder, save = null) -> Vector3:
	var mp := mast_pos(bay_builder, save)
	var bid := active_berth_id(save)
	var bspec: Dictionary = berth_info(bid, bay_builder, save)
	return mp + (bspec["dock_offset"] as Vector3)

func near_active_berth_mast(pos: Vector3, bay_builder, reach := 26.0, save = null) -> bool:
	if not has_mast(bay_builder):
		return false
	var mp := mast_pos(bay_builder, save)
	if mp != Vector3.ZERO and absf(pos.y - mp.y) <= 12.0 and Vector2(pos.x - mp.x, pos.z - mp.z).length() <= reach:
		return true
	var bid := active_berth_id(save)
	if bid == "first_light" or is_frontier_berth(bid):
		var pp := ground_pad_pos(bay_builder, save)
		if pp != Vector3.ZERO and absf(pos.y - pp.y) <= 6.0 and Vector2(pos.x - pp.x, pos.z - pp.z).length() <= reach:
			return true
	return false

func near_mast(pos: Vector3, bay_builder, reach := 9.0, save = null) -> bool:
	if not has_mast(bay_builder):
		return false
	if near_active_berth_mast(pos, bay_builder, reach, save):
		return true
	var fl_mp := first_light_mast_pos(bay_builder)
	if fl_mp != Vector3.ZERO and absf(pos.y - fl_mp.y) <= 12.0 and Vector2(pos.x - fl_mp.x, pos.z - fl_mp.z).length() <= reach:
		return true
	if save != null:
		for fb in frontier_berths(save, bay_builder):
			var fmp := frontier_mast_pos(frontier_chunk_from_berth(fb), bay_builder)
			if fmp != Vector3.ZERO and absf(pos.y - fmp.y) <= 12.0 and Vector2(pos.x - fmp.x, pos.z - fmp.z).length() <= reach:
				return true
	var pp := ground_pad_pos(bay_builder, save)
	return pp != Vector3.ZERO and absf(pos.y - pp.y) <= 6.0 and Vector2(pos.x - pp.x, pos.z - pp.z).length() <= reach

func near_ground_pad(pos: Vector3, bay_builder, reach := 5.8, save = null) -> bool:
	if not has_mast(bay_builder):
		return false
	var pp := ground_pad_pos(bay_builder, save)
	return pp != Vector3.ZERO and absf(pos.y - pp.y) <= 3.0 and Vector2(pos.x - pp.x, pos.z - pp.z).length() <= reach

func charter_payout(save, buyer_id := "") -> int:
	var bid := buyer_id
	if bid.is_empty() and save != null:
		bid = str(ensure_state(save).get("selected_buyer_id", "orlov_factor"))
	var base := float(int(buyer_spec(bid).get("base_pay", 65)))
	if save != null and "hangar_crane" in save.carrier_upgrades:
		base *= 1.25
	if save != null:
		var ab := active_berth_id(save)
		if is_frontier_berth(ab):
			var fcid := frontier_chunk_from_berth(ab)
			var lvl := 0
			if save.frontier_state is Dictionary:
				var sets: Dictionary = (save.frontier_state as Dictionary).get("settlements", {}) as Dictionary
				if sets.has(fcid):
					lvl = clampi(int((sets[fcid] as Dictionary).get("level", 0)), 0, 3)
			base *= FrontierContent.frontier_trade_multiplier(lvl)
			if fcid == LanternmouthTerrain.CHUNK_ID and LanternmouthController.is_charter_realized(save):
				var ch_p := LanternmouthController.active_charter_path(save)
				if ch_p == "quarry_foundry" and bid in ["kiln_syndicate", "orlov_factor"]:
					base *= 1.15
				elif ch_p == "timber_fishery" and bid == "bellwater_factor":
					base *= 1.15
	return mini(roundi(base), int(buyer_spec(bid).get("shift_budget", 200)))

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
	FrontierContent.reconcile_frontier_masts(save, bay_builder)
	var st := ensure_state(save)
	resolve_valid_berth(save, bay_builder)
	charters_completed = int(st.get("charters_completed", 0))
	var ac: Dictionary = st["active_contract"]
	charter_active = bool(ac.get("active", false))
	charter_progress = float(ac.get("progress", 0.0))
	var saved_dock := str(st.get("dock_state", "docked" if save.sky_harbour_docked else "patrol"))
	if (save.sky_harbour_docked or saved_dock in ["docked", "approaching", "wind_hold"]) and has_mast(bay_builder) and mast_pos(bay_builder, save) != Vector3.ZERO:
		dock_state = saved_dock if saved_dock in ["docked", "approaching", "wind_hold"] else "docked"
		approach_t = float(st.get("approach_t", 1.0 if dock_state == "docked" else 0.0))
		carrier.external_control = true
		var dst := target_dock_pos(bay_builder, save)
		var dyaw := float(berth_info(active_berth_id(save), bay_builder, save).get("dock_yaw", 0.0))
		if dock_state == "docked":
			carrier.pos = dst
			carrier.yaw = dyaw
			carrier.speed = 0.0
			save.sky_harbour_docked = true
		else:
			_approach_from = dst + Vector3(sin(dyaw), 0.0, -cos(dyaw)) * 140.0 + Vector3(0.0, 90.0, 0.0)
			_approach_yaw = dyaw
			var s := approach_t * approach_t * (3.0 - 2.0 * approach_t)
			carrier.pos = _approach_from.lerp(dst, s)
			carrier.yaw = dyaw
			carrier.speed = 0.0
		_update_bridge(carrier, bay_builder, save)
	else:
		dock_state = "patrol"
		st["dock_state"] = "patrol"
		save.sky_harbour_docked = false
		carrier.external_control = false
		if _bridge_root != null:
			_bridge_root.visible = false
	_sync_pad_lift_barge_visuals(save, carrier, bay_builder, float(save.clock))

func call_airship(carrier, bay_builder, save, clock := 150.0) -> Dictionary:
	if not has_mast(bay_builder):
		return {"ok": false, "reason": "Build Airship Mooring Mast [Tab -> Sky Mast] first (Kiln plans: 24s)"}
	var st := ensure_state(save)
	var bid_now := resolve_valid_berth(save, bay_builder)
	var bname := str(berth_info(bid_now, bay_builder, save).get("name", bid_now))
	if dock_state == "docked":
		return {"ok": false, "reason": "CSS Sovereign Dawn is already moored at %s" % bname}
	if dock_state == "approaching":
		return {"ok": false, "reason": "CSS Sovereign Dawn is closing to mooring alignment"}
	if carrier == null:
		return {"ok": false, "reason": "Carrier unavailable"}
	_approach_from = carrier.pos
	_approach_yaw = carrier.yaw
	approach_t = 0.0
	st["approach_t"] = 0.0
	carrier.helm_active = false
	carrier.external_control = true
	if is_wind_held(clock):
		dock_state = "wind_hold"
		st["dock_state"] = "wind_hold"
		return {"ok": true, "wind_held": true, "msg": "WIND HOLD: Exposed squall holding CSS Sovereign Dawn clear of %s — will moor automatically once wind eases (sheltered skiff still open)." % bname}
	dock_state = "approaching"
	st["dock_state"] = "approaching"
	return {"ok": true, "msg": "Hailed CSS Sovereign Dawn — 310 m carrier descending to %s!" % bname}

func release_airship(carrier, save) -> Dictionary:
	if dock_state == "patrol":
		return {"ok": false, "reason": "CSS Sovereign Dawn is already out on sky patrol"}
	var st := ensure_state(save)
	var lit: Dictionary = st["lift_in_transit"]
	if bool(lit.get("active", false)):
		return {"ok": false, "reason": "Cannot cast off while Mast Cargo Lift holds suspended %s crate!" % str(lit.get("mat", "cargo")).capitalize()}
	var ac: Dictionary = st["active_contract"]
	if bool(ac.get("active", false)) and str(ac.get("stage", "")) == "loading":
		return {"ok": false, "reason": "Finish or cancel Bulk Buyer loading before casting off"}
	dock_state = "patrol"
	st["dock_state"] = "patrol"
	st["approach_t"] = 0.0
	if save != null:
		save.sky_harbour_docked = false
	if carrier != null:
		carrier.external_control = false
		carrier.target_alt = 265.0
	if _bridge_root != null:
		_bridge_root.visible = false
	return {"ok": true, "msg": "Cast off hawsers! CSS Sovereign Dawn resuming 4-region sky patrol."}

func change_berth(berth_id: String, carrier, bay_builder, save, clock := 150.0) -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "Unknown airship berth"}
	var is_fr := is_frontier_berth(berth_id)
	if not is_fr and not BERTHS.has(berth_id):
		return {"ok": false, "reason": "Unknown airship berth"}
	if not has_mast(bay_builder):
		return {"ok": false, "reason": "Build Airship Mooring Mast before switching berths"}
	if is_fr:
		var fcid := frontier_chunk_from_berth(berth_id)
		if not (fcid in save.frontier_claims) or frontier_mast_pos(fcid, bay_builder) == Vector3.ZERO:
			return {"ok": false, "reason": "Build an Airship Mooring Mast on claimed Frontier Island %s first" % fcid}
	elif berth_id == "first_light" and first_light_mast_pos(bay_builder) == Vector3.ZERO:
		return {"ok": false, "reason": "Build First Light Airship Mooring Mast before selecting First Light Berth"}
	elif berth_id == "kiln_crown":
		var kiln_walked := bool((save.hub_states.get("kiln", {}) as Dictionary).get("crown_lift_walked", false))
		if not kiln_walked:
			return {"ok": false, "reason": "Walk Kiln Crown Lift [Z] first to staff Kiln Crown High-Rim Mast"}
	var st := ensure_state(save)
	var lit: Dictionary = st["lift_in_transit"]
	if bool(lit.get("active", false)):
		return {"ok": false, "reason": "Clear suspended Mast Lift crate before changing berth"}
	var ac: Dictionary = st["active_contract"]
	if bool(ac.get("active", false)) and str(ac.get("stage", "")) == "loading":
		return {"ok": false, "reason": "Finish Bulk Buyer loading before switching berth"}
	var prev_b := str(st.get("berth_id", "first_light"))
	if (is_fr or is_frontier_berth(prev_b)) and prev_b != berth_id and not (st["pad_crates"] as Array).is_empty():
		return {"ok": false, "reason": "Clear Mast Ground Pad crates [F / 0] before shifting between First Light & Frontier berths"}
	var bname := str(berth_info(berth_id, bay_builder, save).get("name", berth_id))
	if prev_b == berth_id and dock_state == "docked":
		return {"ok": false, "reason": "Already moored at %s" % bname}
	st["berth_id"] = berth_id
	if dock_state in ["docked", "approaching", "wind_hold"] and carrier != null:
		_approach_from = carrier.pos
		_approach_yaw = carrier.yaw
		approach_t = 0.0
		st["approach_t"] = 0.0
		save.sky_harbour_docked = false
		if is_wind_held(clock):
			dock_state = "wind_hold"
			st["dock_state"] = "wind_hold"
			return {"ok": true, "berth_id": berth_id, "wind_held": true, "msg": "Berth set to %s (WIND HOLD until squall clears)." % bname}
		dock_state = "approaching"
		st["dock_state"] = "approaching"
		return {"ok": true, "berth_id": berth_id, "msg": "Shifting CSS Sovereign Dawn berth -> %s!" % bname}
	return {"ok": true, "berth_id": berth_id, "msg": "Selected Airship Berth: %s (press [1] to hail)." % bname}

func cycle_berth(carrier, bay_builder, save, clock := 150.0) -> Dictionary:
	var order := all_berth_order(save, bay_builder)
	var cur := active_berth_id(save)
	var idx := order.find(cur)
	if idx < 0:
		idx = 0
	var skipped_kiln_crown := false
	for step_i in range(1, order.size() + 1):
		var cand: String = str(order[(idx + step_i) % order.size()])
		if cand == "kiln_crown" and not bool((save.hub_states.get("kiln", {}) as Dictionary).get("crown_lift_walked", false)):
			skipped_kiln_crown = true
			continue
		if cand != cur:
			var cb_res := change_berth(cand, carrier, bay_builder, save, clock)
			if skipped_kiln_crown and bool(cb_res.get("ok", false)):
				cb_res["msg"] = str(cb_res.get("msg", "")) + " (Kiln Crown Mast unlocks after riding Kiln Bay's Crown Lift up from Engine Quay)"
				cb_res["kiln_crown_hint"] = true
			return cb_res
	if skipped_kiln_crown:
		return {"ok": false, "reason": "Kiln Crown Mast not charted yet — ride Kiln Bay's Crown Lift up from Engine Quay first (or build a Frontier Island Airship Mast)."}
	return {"ok": false, "reason": "No alternate staffed mast berth available"}

func cycle_buyer(save) -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	var st := ensure_state(save)
	var cur := str(st.get("selected_buyer_id", "orlov_factor"))
	var ids := ["orlov_factor", "kiln_syndicate", "bellwater_factor"]
	var nxt: String = str(ids[(ids.find(cur) + 1) % ids.size()])
	st["selected_buyer_id"] = nxt
	var bs := buyer_spec(nxt)
	var bud := int((st["bulk_buyers"].get(nxt, {}) as Dictionary).get("budget", 0))
	return {"ok": true, "buyer_id": nxt, "msg": "Selected Bulk Buyer: %s (%s · Budget: %ds)" % [str(bs["short"]), str(bs["lot_label"]), bud]}

func load_onboard_store(res_id: String, qty: int, save, bay_builder) -> Dictionary:
	## Transfers finite materials from First Light yard OR local Frontier Staging Rack up to Sovereign Dawn's onboard Sky-Workshop hopper (ZERO home teleport!).
	if save == null or qty <= 0 or not save.resources.has(res_id):
		return {"ok": false, "reason": "Invalid material"}
	var bid_now := active_berth_id(save)
	if dock_state != "docked" or (bid_now != "first_light" and not is_frontier_berth(bid_now)):
		return {"ok": false, "reason": "Moor CSS Sovereign Dawn at First Light or a Frontier Mast to hoist local stores aboard"}
	if is_frontier_berth(bid_now):
		var fsid := BayEngineering.frontier_site_id(frontier_chunk_from_berth(bid_now))
		BayEngineering.sync_frontier_sites(save)
		var avail_f := int(BayEngineering.rack_items(save, fsid).get(res_id, 0))
		if avail_f < qty:
			return {"ok": false, "reason": "Need %d %s in local Frontier Staging Rack (have %d — no Home teleport!)" % [qty, res_id.capitalize().replace("_", " "), avail_f]}
		if not BayEngineering.debit_rack(save, fsid, {res_id: qty}):
			return {"ok": false, "reason": "Local Frontier Staging Rack lacks %d %s" % [qty, res_id.capitalize().replace("_", " ")]}
		var now_f := receive_onboard_supply(res_id, qty, save)
		return {"ok": true, "msg": "Hoisted +%d %s up 48 m Frontier Mast Lift into Sky-Workshop stores (%d aboard)." % [qty, res_id.capitalize().replace("_", " "), now_f]}
	var avail := int(save.resources.get(res_id, 0))
	if avail < qty:
		return {"ok": false, "reason": "Need %d %s in First Light yard (have %d)" % [qty, res_id.capitalize().replace("_", " "), avail]}
	save.resources[res_id] = avail - qty
	var now_amt := receive_onboard_supply(res_id, qty, save)
	return {"ok": true, "msg": "Hoisted +%d %s into CSS Sovereign Dawn Sky-Workshop stores (%d aboard)." % [qty, res_id.capitalize().replace("_", " "), now_amt]}

func collect_pad_crate(save) -> Dictionary:
	## Manual [F] pickup at the Mast Ground Transfer Pad — moves 1 physical crate into First Light yard OR local Frontier Staging Rack and unblocks a full pad!
	if save == null:
		return {"ok": false, "reason": "No save"}
	var bid_now := active_berth_id(save)
	var st := ensure_state(save)
	var pad: Array = st["pad_crates"]
	if pad.is_empty():
		return {"ok": false, "reason": "Mast Ground Transfer Pad is empty (0/%d)" % PAD_CAP}
	var peek_mat := str(pad[0])
	var rk := peek_mat if save.resources.has(peek_mat) else "fittings"
	if is_frontier_berth(bid_now):
		var fsid := BayEngineering.frontier_site_id(frontier_chunk_from_berth(bid_now))
		BayEngineering.sync_frontier_sites(save)
		if BayEngineering.rack_total_count(save, fsid) >= BayEngineering.RACK_CAP:
			return {"ok": false, "reason": "Local Frontier Staging Rack full (%d/%d) — unload or consume stock first!" % [BayEngineering.rack_total_count(save, fsid), BayEngineering.RACK_CAP]}
		var mat_f := pop_pad_crate(save)
		rk = mat_f if save.resources.has(mat_f) else "fittings"
		BayEngineering.deposit_crate_to_rack(save, fsid, rk, 1)
		pad_changed_flag = true
		return {"ok": true, "mat": rk, "msg": "Collected +1 %s from Frontier Mast Pad -> Staging Rack (%d/%d left)." % [rk.capitalize().replace("_", " "), pad_crate_count(save), PAD_CAP]}
	var mat := pop_pad_crate(save)
	rk = mat if save.resources.has(mat) else "fittings"
	save.resources[rk] = mini(99999, int(save.resources[rk]) + 1)
	pad_changed_flag = true
	return {"ok": true, "mat": rk, "msg": "Collected +1 %s from Mast Ground Transfer Pad (%d/%d left)." % [rk.capitalize().replace("_", " "), pad_crate_count(save), PAD_CAP]}

func run_bulk_recipe(recipe_id: String, save, bay_builder = null, clock := 150.0) -> Dictionary:
	## Consumes finite onboard stores (topping up from yard at First Light, OR local Frontier Staging Rack at a Frontier berth — ZERO home teleport!),
	## runs the physical Onboard Sky-Workshop cycle, and queues discrete output crates to descend the 48 m Mast Lift -> Ground Pad!
	if save == null:
		return {"ok": false, "reason": "No save"}
	if dock_state != "docked":
		return {"ok": false, "reason": "Moor CSS Sovereign Dawn [1] at Mast first to run Onboard Sky-Workshop"}
	var st := ensure_state(save)
	var job: Dictionary = st["workshop_job"]
	if bool(job.get("active", false)):
		return {"ok": false, "reason": "Onboard Sky-Workshop busy (%d%%) — wait for forge cycle to finish" % roundi(float(job.get("progress", 0.0)) * 100.0)}
	var bid_now := active_berth_id(save)
	var at_fl := (bid_now == "first_light")
	var at_fr := is_frontier_berth(bid_now)
	var fsid := BayEngineering.frontier_site_id(frontier_chunk_from_berth(bid_now)) if at_fr else ""
	var fr_items: Dictionary = {}
	if at_fr:
		BayEngineering.sync_frontier_sites(save)
		fr_items = BayEngineering.rack_items(save, fsid)
	var stores: Dictionary = st["onboard_stores"]
	for rec in BULK_RECIPES:
		if str(rec["id"]) != recipe_id:
			continue
		var ins: Dictionary = rec["in"]
		for k in ins:
			var need := int(ins[k])
			var onb := int(stores.get(k, 0))
			var local_pool := int(save.resources.get(k, 0)) if at_fl else (int(fr_items.get(k, 0)) if at_fr else 0)
			if onb + local_pool < need:
				var where_s := "onboard + yard" if at_fl else ("onboard + Frontier Staging Rack" if at_fr else "onboard stores (load at First Light or Frontier first!)")
				return {"ok": false, "reason": "Need %d %s in %s (have %d)" % [need, str(k).capitalize().replace("_", " "), where_s, onb + local_pool]}
		for k in ins:
			var need := int(ins[k])
			var onb := int(stores.get(k, 0))
			var take_onb := mini(onb, need)
			if take_onb > 0:
				stores[k] = onb - take_onb
				if int(stores[k]) <= 0:
					stores.erase(k)
			var rem := need - take_onb
			if rem > 0:
				if at_fl:
					save.resources[k] = int(save.resources[k]) - rem
				elif at_fr:
					BayEngineering.debit_rack(save, fsid, {str(k): rem})
		var out_crates: Array[String] = []
		var out_d: Dictionary = rec["out"]
		for ok_k in out_d:
			for _c in int(out_d[ok_k]):
				out_crates.append(str(ok_k))
		var op_id := "sky_work:%s:%d" % [recipe_id, int(save.next_lot_id)]
		save.next_lot_id = int(save.next_lot_id) + 1
		st["workshop_job"] = {
			"active": true,
			"recipe_id": recipe_id,
			"progress": 0.0,
			"outputs": out_crates,
			"spools": int(rec.get("spools", 0)),
			"op_id": op_id,
		}
		return {"ok": true, "msg": "Started Onboard Sky-Workshop (%s) — %d crates will descend Mast Lift to Ground Pad!" % [recipe_id, out_crates.size()]}
	return {"ok": false, "reason": "Unknown workshop refit"}

func start_charter(save, clock := 150.0, buyer_id := "") -> Dictionary:
	## Starts a named, funded Archipelago Bulk Buyer contract with finite shift budget, operating fee,
	## physical barge loading, transit, and idempotent receipt settlement (ZERO automatic magic payouts!).
	if save == null:
		return {"ok": false, "reason": "No save"}
	if dock_state != "docked":
		return {"ok": false, "reason": "Moor CSS Sovereign Dawn [1] at Mast first to load Bulk Buyer contract"}
	var st := ensure_state(save)
	var ac: Dictionary = st["active_contract"]
	if bool(ac.get("active", false)):
		return {"ok": false, "reason": "Bulk Buyer contract with %s already underway (%s)" % [str(ac.get("buyer_name", "buyer")), str(ac.get("stage", ""))]}
	var bid := buyer_id if not buyer_id.is_empty() else str(st.get("selected_buyer_id", "orlov_factor"))
	var bspec := buyer_spec(bid)
	var bb: Dictionary = st["bulk_buyers"]
	var bent: Dictionary = bb.get(bid, {"budget": 0, "lots_bought": 0})
	var pay := charter_payout(save, bid)
	if int(bent.get("budget", 0)) < pay:
		return {"ok": false, "reason": "%s shift budget spent (%ds left — needs %ds; wait for next shift or switch buyer [9])" % [str(bspec["short"]), int(bent.get("budget", 0)), pay]}
	var items: Dictionary = bspec["items"]
	var cur_berth := active_berth_id(save)
	var at_fl := (cur_berth == "first_light")
	var at_fr := is_frontier_berth(cur_berth)
	var fsid := BayEngineering.frontier_site_id(frontier_chunk_from_berth(cur_berth)) if at_fr else ""
	var fr_items: Dictionary = {}
	if at_fr:
		BayEngineering.sync_frontier_sites(save)
		fr_items = BayEngineering.rack_items(save, fsid)
	var stores: Dictionary = st["onboard_stores"]
	for k in items:
		var need := int(items[k])
		var local_have := int(save.resources.get(k, 0)) if at_fl else (int(fr_items.get(k, 0)) if at_fr else 0)
		var have := int(stores.get(k, 0)) + local_have
		if have < need:
			return {"ok": false, "reason": "Need %s in %s for %s" % [str(bspec["lot_label"]), "onboard + Frontier Staging Rack" if at_fr else "onboard/local stores", str(bspec["short"])]}
	var paid_drum := false
	var fee_cash := 0
	if int(save.fuel_drums) >= 1:
		paid_drum = true
	elif int(save.scrip) >= AIRSHIP_DISPATCH_FEE:
		fee_cash = AIRSHIP_DISPATCH_FEE
	else:
		return {"ok": false, "reason": "Need 1 Fuel Drum or %d scrip airship mooring dispatch fee" % AIRSHIP_DISPATCH_FEE}
	var taken_onb: Dictionary = {}
	for k in items:
		var need := int(items[k])
		var onb := int(stores.get(k, 0))
		var take_onb := mini(onb, need)
		if take_onb > 0:
			taken_onb[str(k)] = take_onb
			stores[k] = onb - take_onb
			if int(stores[k]) <= 0:
				stores.erase(k)
		var rem := need - take_onb
		if rem > 0:
			if at_fl:
				save.resources[k] = int(save.resources[k]) - rem
			elif at_fr:
				BayEngineering.debit_rack(save, fsid, {str(k): rem})
	if paid_drum:
		save.fuel_drums -= 1
	else:
		save.scrip -= fee_cash
	bent["budget"] = int(bent["budget"]) - pay
	bb[bid] = bent
	var op_id := "sky_bulk:%s:%d" % [bid, int(save.next_lot_id)]
	save.next_lot_id = int(save.next_lot_id) + 1
	st["active_contract"] = {
		"active": true,
		"buyer_id": bid,
		"buyer_name": str(bspec["name"]),
		"stage": "loading",
		"progress": 0.0,
		"items": items.duplicate(),
		"taken_onboard": taken_onb,
		"gross": pay,
		"dispatch_fee": fee_cash,
		"paid_with_drum": paid_drum,
		"op_id": op_id,
		"berth_id": cur_berth,
		"wind_held": is_wind_held(clock),
		"shift_index": int(save.shift_index),
	}
	charter_active = true
	charter_progress = 0.0
	var fee_txt := "1 Fuel Drum" if paid_drum else "%d scrip" % fee_cash
	var wh_txt := " (HOLDING IN SQUALL)" if is_wind_held(clock) else ""
	return {"ok": true, "op_id": op_id, "msg": "Loading %s for %s (+%d gross, %s fee)%s!" % [str(bspec["lot_label"]), str(bspec["short"]), pay, fee_txt, wh_txt]}

func cancel_bulk_contract(save) -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	var st := ensure_state(save)
	var ac: Dictionary = st["active_contract"]
	if not bool(ac.get("active", false)):
		return {"ok": false, "reason": "No active Bulk Buyer contract"}
	if str(ac.get("stage", "")) != "loading":
		return {"ok": false, "reason": "Barge already under way — wait for handoff"}
	var items: Dictionary = ac.get("items", {})
	var taken_onb: Dictionary = ac.get("taken_onboard", {})
	var contract_berth := str(ac.get("berth_id", "first_light"))
	var c_is_fr := is_frontier_berth(contract_berth)
	var c_fsid := BayEngineering.frontier_site_id(frontier_chunk_from_berth(contract_berth)) if c_is_fr else ""
	if c_is_fr:
		BayEngineering.sync_frontier_sites(save)
	for k in items:
		var tot_k := int(items[k])
		var back_onb := mini(tot_k, int(taken_onb.get(k, 0))) if (contract_berth == "first_light" or c_is_fr) else tot_k
		var back_local := tot_k - back_onb
		if back_onb > 0:
			receive_onboard_supply(str(k), back_onb, save)
		if back_local > 0:
			if c_is_fr:
				var room := maxi(0, BayEngineering.RACK_CAP - BayEngineering.rack_total_count(save, c_fsid))
				var to_rk := mini(back_local, room)
				if to_rk > 0:
					BayEngineering.deposit_crate_to_rack(save, c_fsid, str(k), to_rk)
				if to_rk < back_local:
					receive_onboard_supply(str(k), back_local - to_rk, save)
			elif save.resources.has(k):
				save.resources[k] = mini(99999, int(save.resources[k]) + back_local)
	if bool(ac.get("paid_with_drum", false)):
		save.fuel_drums = mini(999, int(save.fuel_drums) + 1)
	else:
		save.scrip += int(ac.get("dispatch_fee", 0))
	var bid := str(ac.get("buyer_id", ""))
	var ac_shift := int(ac.get("shift_index", int(save.shift_index)))
	if (st["bulk_buyers"] as Dictionary).has(bid) and ac_shift == int(save.shift_index):
		var bent: Dictionary = st["bulk_buyers"][bid]
		var max_bud := int(buyer_spec(bid).get("shift_budget", 200))
		bent["budget"] = mini(max_bud, int(bent.get("budget", 0)) + int(ac.get("gross", 0)))
		st["bulk_buyers"][bid] = bent
	ac["active"] = false
	ac["stage"] = "idle"
	ac["progress"] = 0.0
	ac["buyer_id"] = ""
	ac["buyer_name"] = ""
	ac["items"] = {}
	ac["taken_onboard"] = {}
	ac["gross"] = 0
	ac["dispatch_fee"] = 0
	ac["op_id"] = ""
	ac["berth_id"] = "first_light"
	charter_active = false
	charter_progress = 0.0
	return {"ok": true, "msg": "Cancelled Bulk Buyer loading — cargo, fee & buyer budget restored cleanly."}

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

func _update_bridge(carrier, bay_builder, save = null) -> void:
	if _bridge_root == null:
		return
	if dock_state != "docked" or not has_mast(bay_builder) or carrier == null:
		_bridge_root.visible = false
		return
	_bridge_root.visible = true
	var bid_br := active_berth_id(save) if save != null else "first_light"
	var mast_deck: Vector3
	var carrier_anchor: Vector3
	var hawser_anchor: Vector3
	if is_frontier_berth(bid_br):
		var bsp_br: Dictionary = berth_info(bid_br, bay_builder, save)
		var sdir_br: Vector3 = bsp_br.get("sea_dir", Vector3(0.0, 0.0, -1.0)) as Vector3
		mast_deck = mast_pos(bay_builder, save) + Vector3(0.0, 48.0, 0.0) + sdir_br * 3.5
		carrier_anchor = carrier.local_to_world(Vector3(-Leviathan.DECK_HALF_WID, Leviathan.DECK_OFFSET_Y, 0.0))
		hawser_anchor = carrier.local_to_world(Vector3(-Leviathan.DECK_HALF_WID - 1.5, Leviathan.DECK_OFFSET_Y - 1.5, 4.0))
	else:
		mast_deck = mast_pos(bay_builder, save) + Vector3(0.0, 48.0, -3.5)
		carrier_anchor = carrier.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y, Leviathan.DECK_HALF_LEN - 2.0))
		hawser_anchor = carrier.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y - 1.5, Leviathan.DECK_HALF_LEN + 2.0))
	_place_span(_gangway_mesh, mast_deck, carrier_anchor)
	_place_cyl_span(_hawser_mesh, mast_deck + Vector3(0.0, 1.2, 0.0), hawser_anchor)
	if _lamp_a != null:
		_lamp_a.position = mast_deck + Vector3(0.0, 1.1, 0.0)
	if _lamp_b != null:
		_lamp_b.position = carrier_anchor + Vector3(0.0, 1.2, 0.0)

func _sync_pad_lift_barge_visuals(save, carrier, bay_builder, clock: float) -> void:
	if save == null:
		return
	var built := has_mast(bay_builder)
	var st := ensure_state(save)
	var bid_now := active_berth_id(save)
	var active_mp := mast_pos(bay_builder, save)
	var pp := ground_pad_pos(bay_builder, save)
	var is_fr_now := is_frontier_berth(bid_now)
	var pad_lbl_dest := "FRONTIER STAGING RACK" if is_fr_now else "FIRST LIGHT YARD"
	if _remote_mast_root != null:
		var show_rm := built and bid_now == "kiln_crown"
		_remote_mast_root.visible = show_rm
		if show_rm:
			_remote_mast_root.position = BERTHS["kiln_crown"]["fixed_mast_pos"] as Vector3
	if _pad_root != null:
		_pad_root.visible = built and pp != Vector3.ZERO
		if _pad_root.visible:
			_pad_root.position = pp
			var pad: Array = st["pad_crates"]
			for i in _pad_crate_nodes.size():
				_pad_crate_nodes[i].visible = (i < pad.size())
			var lit: Dictionary = st["lift_in_transit"]
			var hr := str(lit.get("held_reason", ""))
			if _pad_label != null:
				if hr == "pad_full":
					_pad_label.text = "MAST GROUND PAD · %d/%d FULL!\nLIFT HELD — RIG CABLE [R] OR PICK UP [F]" % [pad.size(), PAD_CAP]
					(_pad_label as WorldSign).set_sign_color(Color("#ff8866"))
				elif hr == "wind_hold":
					_pad_label.text = "MAST GROUND PAD · %d/%d\nWIND HOLD — SQUALL ACTIVE" % [pad.size(), PAD_CAP]
					(_pad_label as WorldSign).set_sign_color(Color("#ffba5a"))
				else:
					_pad_label.text = "MAST GROUND PAD [F / R] · %d/%d CRATES\nSOVEREIGN DAWN -> %s" % [pad.size(), PAD_CAP, pad_lbl_dest]
					(_pad_label as WorldSign).set_sign_color(Color("#ffe394"))
	if _lift_car_root != null:
		var lit: Dictionary = st["lift_in_transit"]
		var show_lift := built and (bid_now == "first_light" or is_fr_now) and active_mp != Vector3.ZERO and pp != Vector3.ZERO and bool(lit.get("active", false))
		_lift_car_root.visible = show_lift
		if show_lift:
			var top_p := active_mp + Vector3(0.0, 47.0, -1.8)
			var bot_p := pp + Vector3(0.0, 1.4, 0.0)
			var pr := clampf(float(lit.get("progress", 0.0)), 0.0, 1.0)
			_lift_car_root.position = top_p.lerp(bot_p, pr)
			var held := not str(lit.get("held_reason", "")).is_empty()
			if _lift_lamp_mat != null:
				_lift_lamp_mat.albedo_color = Color("#ff5038") if held else Palette.AMBER_GLOW
				_lift_lamp_mat.emission = Color("#ff4028") if held else Palette.AMBER_GLOW
	if _barge_root != null:
		var ac: Dictionary = st["active_contract"]
		var show_barge := built and (dock_state == "docked" or bool(ac.get("active", false)))
		_barge_root.visible = show_barge
		if show_barge:
			var b_bid := str(ac.get("berth_id", bid_now)) if (bool(ac.get("active", false)) and not str(ac.get("berth_id", "")).is_empty()) else bid_now
			var bspec: Dictionary = berth_info(b_bid, bay_builder, save)
			var b_mp: Vector3 = first_light_mast_pos(bay_builder) if b_bid == "first_light" else (bspec["fixed_mast_pos"] as Vector3)
			var base_barge := b_mp + (bspec["barge_offset"] as Vector3)
			base_barge.y = 0.18 + sin(clock * 1.4) * 0.10
			var b_sea: Vector3 = (bspec.get("sea_dir", Vector3(0.0, 0.0, -1.0)) as Vector3) if is_frontier_berth(b_bid) else Vector3(0.0, 0.0, -1.0)
			var b_yaw := atan2(-b_sea.x, -b_sea.z) if is_frontier_berth(b_bid) else 0.0
			if bool(ac.get("active", false)):
				var ast := str(ac.get("stage", "loading"))
				var apr := clampf(float(ac.get("progress", 0.0)), 0.0, 1.0)
				if ast == "in_transit":
					_barge_root.position = base_barge + b_sea * (apr * 72.0)
					_barge_root.rotation.y = b_yaw
				elif ast == "handoff":
					_barge_root.position = base_barge + b_sea * 72.0
					_barge_root.rotation.y = b_yaw + 0.25
				else:
					_barge_root.position = base_barge
					_barge_root.rotation.y = b_yaw
				if _barge_label != null:
					var w_tag := " [WIND HOLD]" if bool(ac.get("wind_held", false)) else ""
					_barge_label.text = "%s\n%s %d%%%s" % [str(ac.get("buyer_name", "Bulk Buyer")), ast.to_upper(), roundi(apr * 100.0), w_tag]
			else:
				_barge_root.position = base_barge
				_barge_root.rotation.y = 0.12
				var sb := buyer_spec(str(st.get("selected_buyer_id", "orlov_factor")))
				var sbud := int((st["bulk_buyers"].get(str(sb["id"]), {}) as Dictionary).get("budget", 0))
				if _barge_label != null:
					_barge_label.text = "%s\nREADY FOR BULK CONTRACT · BUDGET %ds" % [str(sb["short"]), sbud]

func step(dt: float, clock: float, save, carrier, bay_builder) -> void:
	last_event_msg = ""
	pad_changed_flag = false
	if save == null:
		return
	var st := ensure_state(save)
	var cur_bid_s := resolve_valid_berth(save, bay_builder)
	var cur_bname := str(berth_info(cur_bid_s, bay_builder, save).get("name", cur_bid_s))
	if not has_mast(bay_builder) or mast_pos(bay_builder, save) == Vector3.ZERO:
		if dock_state != "patrol":
			dock_state = "patrol"
			st["dock_state"] = "patrol"
			save.sky_harbour_docked = false
			if carrier != null:
				carrier.external_control = false
		_sync_pad_lift_barge_visuals(save, carrier, bay_builder, clock)
		return

	var windy := is_wind_held(clock)
	# 1. Mooring approach / Wind Hold / Docked hover
	if dock_state == "wind_hold" and carrier != null:
		carrier.external_control = true
		carrier.speed = 0.0
		if not windy:
			dock_state = "approaching"
			st["dock_state"] = "approaching"
			last_event_msg = "Squall eased — CSS Sovereign Dawn resuming approach to %s!" % cur_bname
	elif dock_state == "approaching" and carrier != null:
		if windy:
			dock_state = "wind_hold"
			st["dock_state"] = "wind_hold"
			st["approach_t"] = approach_t
			last_event_msg = "WIND HOLD: Exposed squall paused CSS Sovereign Dawn mooring approach."
		else:
			approach_t = minf(1.0, approach_t + dt / APPROACH_DURATION)
			st["approach_t"] = approach_t
			var s := approach_t * approach_t * (3.0 - 2.0 * approach_t)
			var dst := target_dock_pos(bay_builder, save)
			var dyaw_a := float(berth_info(active_berth_id(save), bay_builder, save).get("dock_yaw", 0.0))
			carrier.external_control = true
			carrier.pos = _approach_from.lerp(dst, s)
			carrier.yaw = wrapf(_approach_yaw + wrapf(dyaw_a - _approach_yaw, -PI, PI) * s, -PI, PI)
			carrier.speed = 0.0
			if approach_t >= 1.0:
				dock_state = "docked"
				st["dock_state"] = "docked"
				save.sky_harbour_docked = true
				_update_bridge(carrier, bay_builder, save)
				last_event_msg = "CSS Sovereign Dawn moored fast at %s! [K] Workshop, Bulk Buyers & Deck Boarding." % cur_bname
	elif dock_state == "docked" and carrier != null:
		var dst := target_dock_pos(bay_builder, save)
		var dyaw_d := float(berth_info(active_berth_id(save), bay_builder, save).get("dock_yaw", 0.0))
		carrier.external_control = true
		carrier.pos = dst + Vector3(0.0, sin(clock * 0.9) * 0.14, 0.0)
		carrier.yaw = dyaw_d
		_update_bridge(carrier, bay_builder, save)

	# 2. Onboard Sky-Workshop finite processing -> lift_out_queue + pending_spools
	var job: Dictionary = st["workshop_job"]
	if bool(job.get("active", false)):
		job["progress"] = minf(1.0, float(job.get("progress", 0.0)) + dt / WORKSHOP_CYCLE_S)
		if float(job["progress"]) >= 1.0:
			var outs: Array = job.get("outputs", [])
			var sp_out := int(job.get("spools", 0))
			var q: Array = st["lift_out_queue"]
			for om in outs:
				q.append(str(om))
			if sp_out > 0:
				st["pending_spools"] = mini(64, int(st.get("pending_spools", 0)) + sp_out)
			if cur_bid_s == "first_light" or is_frontier_berth(cur_bid_s):
				last_event_msg = "Onboard Sky-Workshop finished %s — lowering %d crates down 48 m Mast Lift!" % [str(job.get("recipe_id", "")), outs.size()]
			else:
				last_event_msg = "Onboard Sky-Workshop finished %s at %s — %d crates queued in Mast Lift bay (moor at First Light or Frontier Mast to lower)!" % [str(job.get("recipe_id", "")), cur_bname, outs.size()]
			job["active"] = false
			job["progress"] = 0.0
			job["outputs"] = []
			job["spools"] = 0

	# 3. Physical 48 m Vertical Mast Cargo Lift -> First Light OR Frontier Mast Ground Transfer Pad (with Wind Hold & Pad-Full Backpressure!)
	var lit: Dictionary = st["lift_in_transit"]
	var q_arr: Array = st["lift_out_queue"]
	var pad: Array = st["pad_crates"]
	var can_lower_here := (cur_bid_s == "first_light" or is_frontier_berth(cur_bid_s))
	if not bool(lit.get("active", false)) and not q_arr.is_empty() and dock_state == "docked" and can_lower_here:
		var nxt_m := str(q_arr.pop_front())
		var take_sp := int(st.get("pending_spools", 0))
		st["pending_spools"] = 0
		lit["active"] = true
		lit["mat"] = nxt_m
		lit["progress"] = 0.0
		lit["held_reason"] = "wind_hold" if windy else ""
		lit["spools"] = take_sp
	if bool(lit.get("active", false)):
		if windy:
			lit["held_reason"] = "wind_hold"
		else:
			var next_pr := minf(1.0, float(lit.get("progress", 0.0)) + dt / LIFT_CYCLE_S)
			lit["progress"] = next_pr
			if next_pr >= 1.0:
				if pad.size() >= PAD_CAP or bool(st.get("pad_blocked", false)):
					lit["held_reason"] = "pad_full"
					st["pad_blocked"] = true
				else:
					pad.append(str(lit["mat"]))
					var deliv_sp := int(lit.get("spools", 0))
					if deliv_sp > 0:
						save.cable_spools = mini(999, int(save.cable_spools) + deliv_sp)
					lit["active"] = false
					lit["mat"] = ""
					lit["progress"] = 0.0
					lit["held_reason"] = ""
					lit["spools"] = 0
					st["pad_blocked"] = (pad.size() >= PAD_CAP)
					pad_changed_flag = true
			else:
				lit["held_reason"] = ""
	elif pad.size() < PAD_CAP:
		st["pad_blocked"] = false

	# 4. Named Funded Bulk Buyer Contract (loading -> in_transit -> handoff -> idempotent receipt!)
	var ac: Dictionary = st["active_contract"]
	if bool(ac.get("active", false)):
		var ast := str(ac.get("stage", "loading"))
		if ast == "loading":
			ac["wind_held"] = windy
			if not windy:
				ac["progress"] = minf(1.0, float(ac.get("progress", 0.0)) + dt / CONTRACT_LOAD_S)
				if float(ac["progress"]) >= 1.0:
					ac["stage"] = "in_transit"
					ac["progress"] = 0.0
					last_event_msg = "%s loaded — Bulk Barge departing for handoff!" % str(ac.get("buyer_name", "Bulk Buyer"))
		elif ast == "in_transit":
			ac["wind_held"] = false
			ac["progress"] = minf(1.0, float(ac.get("progress", 0.0)) + dt / CONTRACT_TRANSIT_S)
			if float(ac["progress"]) >= 1.0:
				ac["stage"] = "handoff"
				ac["progress"] = 0.0
		elif ast == "handoff":
			ac["wind_held"] = false
			ac["progress"] = minf(1.0, float(ac.get("progress", 0.0)) + dt / CONTRACT_HANDOFF_S)
			if float(ac["progress"]) >= 1.0:
				var op_id := str(ac.get("op_id", ""))
				var pay := int(ac.get("gross", 0))
				var bname := str(ac.get("buyer_name", "Bulk Buyer"))
				var items: Dictionary = (ac.get("items", {}) as Dictionary).duplicate()
				var bid := str(ac.get("buyer_id", "orlov_factor"))
				if op_id.is_empty() or not save.completed_ops.has(op_id):
					if not op_id.is_empty():
						save.completed_ops[op_id] = {"ok": true, "gross": pay, "clock": clock}
					var ac_berth := str(ac.get("berth_id", "first_light"))
					var ac_is_fr := is_frontier_berth(ac_berth)
					var rcpt_name := (bname + " (Frontier)") if ac_is_fr else bname
					save.scrip += pay
					save.trade_income += pay
					save.record_receipt("sky_harbour", rcpt_name, items, pay, clock, op_id)
					var g_tons := 0
					for _bk in items:
						g_tons += int(items[_bk])
					if ac_is_fr:
						var f_cid := frontier_chunk_from_berth(ac_berth)
						FrontierContent.record_frontier_freight(save, f_cid, maxi(2, g_tons))
						var f_st := FrontierContent.ensure_save_state(save)
						f_st["frontier_charters_completed"] = mini(99999, int(f_st.get("frontier_charters_completed", 0)) + 1)
						if f_cid == LanternmouthTerrain.CHUNK_ID:
							LanternmouthController.record_bulk_charter_export(save, items, clock)
					else:
						var g_dist := "orlov" if bid == "orlov_factor" else ("kiln" if bid == "kiln_syndicate" else "bellwater")
						BayArchipelagoGrowth.record_freight(save, g_dist, maxi(2, g_tons))
					st["charters_completed"] = int(st.get("charters_completed", 0)) + 1
					charters_completed = int(st["charters_completed"])
					if (st["bulk_buyers"] as Dictionary).has(bid):
						var bent: Dictionary = st["bulk_buyers"][bid]
						bent["lots_bought"] = int(bent.get("lots_bought", 0)) + 1
						st["bulk_buyers"][bid] = bent
					var ch_method := str(berth_info(ac_berth, bay_builder, save).get("chapter_method", "first_light_mast"))
					var wb_ch: Dictionary = save.chapters.get("workshop_over_bay", {})
					if str(wb_ch.get("state", "unseen")) != "complete":
						save.chapters["workshop_over_bay"] = {"state": "complete", "method": ch_method, "commissioned_clock": clock}
				ac["active"] = false
				ac["stage"] = "idle"
				ac["progress"] = 0.0
				ac["buyer_id"] = ""
				ac["buyer_name"] = ""
				ac["items"] = {}
				ac["taken_onboard"] = {}
				ac["gross"] = 0
				ac["dispatch_fee"] = 0
				ac["op_id"] = ""
				ac["berth_id"] = "first_light"
				charter_active = false
				charter_progress = 0.0
				last_event_msg = "Bulk Handoff Settled by %s: +%d scrip (%d contracts done)!" % [bname, pay, charters_completed]
		if bool(ac.get("active", false)):
			charter_active = true
			var s_idx := 0.0 if str(ac["stage"]) == "loading" else (1.0 if str(ac["stage"]) == "in_transit" else 2.0)
			charter_progress = clampf((s_idx + float(ac.get("progress", 0.0))) / 3.0, 0.0, 1.0)
	else:
		charter_active = false
		charter_progress = 0.0

	_sync_pad_lift_barge_visuals(save, carrier, bay_builder, clock)

## FM-3: Hides Frontier Mast pad/lift/barge/bridge visuals cleanly when their Frontier chunk is evicted (> 5 km away).
func sync_frontier_visual_visibility(frontier_node, save, bay_builder) -> void:
	if frontier_node == null or save == null:
		return
	var active_c: Dictionary = frontier_node.active_chunks if frontier_node.get("active_chunks") is Dictionary else {}
	var is_chunk_loaded := func(fcid_q: String) -> bool:
		for k in active_c:
			var ent: Variant = active_c[k]
			if ent is Dictionary:
				var ed: Dictionary = ent as Dictionary
				var eid := str(ed.get("id", ""))
				if eid.is_empty() and ed.get("spec") is Dictionary:
					eid = str((ed["spec"] as Dictionary).get("id", ""))
				if eid == fcid_q:
					return true
		return false
	var st := ensure_state(save)
	var bid_now := active_berth_id(save)
	if is_frontier_berth(bid_now):
		var loaded_now := bool(is_chunk_loaded.call(frontier_chunk_from_berth(bid_now)))
		if not loaded_now:
			if _pad_root != null:
				_pad_root.visible = false
			if _lift_car_root != null:
				_lift_car_root.visible = false
			if _barge_root != null:
				_barge_root.visible = false
			if _bridge_root != null:
				_bridge_root.visible = false
		else:
			var hm := has_mast(bay_builder)
			if _pad_root != null:
				_pad_root.visible = hm
			if _barge_root != null:
				_barge_root.visible = hm
			if _bridge_root != null:
				_bridge_root.visible = hm and dock_state == "docked"
	var ac: Dictionary = st.get("active_contract", {}) as Dictionary
	if bool(ac.get("active", false)):
		var ac_bid := str(ac.get("berth_id", ""))
		if is_frontier_berth(ac_bid) and not is_chunk_loaded.call(frontier_chunk_from_berth(ac_bid)):
			if _barge_root != null:
				_barge_root.visible = false
