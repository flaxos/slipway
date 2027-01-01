extends Node3D
## Sprint P4 · Grounded Bay Logistics Rigging Network.
## Connects beach salvage nodes, pylons, cranes, cliff cargo hoists & slipway winches to the
## Shipwright Workbench / Covered Pier using Cable Spools. Every connected Source <-> Depot path
## hauls real resources continuously along swaying catenary cables with animated brass pulley blocks
## and moving timber cargo crates, while flagging unconnected stub lines clearly as IDLE.

const WorldSign = preload("res://game/rendering/world_sign.gd")
const Palette = preload("res://game/palette.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const BayOutposts = preload("res://game/bay/bay_outposts.gd")
const BaySkyHarbour = preload("res://game/bay/bay_sky_harbour.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayIndustry = preload("res://game/bay/bay_industry.gd")
const BayFreight = preload("res://game/bay/bay_freight.gd")
const NavBeacons = preload("res://game/world/nav_beacons.gd")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")
const LanternmouthController = preload("res://game/lanternmouth/lanternmouth_controller.gd")

const CYCLE_SECONDS := 3.0      ## Reference transit duration (actual duration scales with span length)
const SOURCE_CADENCE_S := 5.0   ## Discrete crate extraction cadence per connected finite source / tide rack
const MAST_PAD_CADENCE_S := 1.4 ## Brisk discharge cadence pulling lowered Sovereign Dawn crates off the Mast Ground Pad!
const NODE_BUFFER_CAP := 6      ## Per-node crate buffer limit (drives real backpressure)
const PAD_BUFFER_CAP := 4       ## Per-site delivery pad cap (full pad holds crane hook suspended)
const CRANE_SWING_RADIUS_M := 14.0 ## Slewing wharf crane reach from source/relay to delivery pad or depot
const CRANE_CYCLE_SECONDS := 2.4 ## Single slewing jib transfer cycle
const COVERED_SHELTER_RADIUS_M := 10.5 ## Distance within which a completed Covered Pier shelters a davit/cable from rain!
const RAIN_EXPOSED_SPEED_MULT := 0.68  ## Exposed crane/cable work slows down in rain; sheltered transfers stay at 1.0x!
const CAPSTAN_CHARGES_PER_DRUM := 12   ## 1 sealed fuel drum powers 12 mechanical winch/crane transfers (Sprint 05)
const HAND_CRANK_SPEED_MULT := 0.45    ## Hand-crank fallback speed when capstan boiler is out of fuel (never hard-locks!)
const MAX_SPAN_M := 145.0       ## Max grounded cable span between adjacent bay endpoints
const MAX_OUTPOST_SPAN_M := 420.0 ## Long-span inter-island & cliff-top aerial cableways
const ENDPOINT_REACH_M := 6.5   ## On-foot anchoring radius around an endpoint
const ROPE_SEGMENTS := 12
const HEAVY_ROPE_SCALE := 1.65
const FRONTIER_ROPE_SEGMENTS := 32
const FRONTIER_ROPE_RADIUS := 0.10
const FRONTIER_HEAVY_ROPE_RADIUS := 0.13
# Contact dimensions of cable_trolley.glb, authored in art/kit-buildings/build.py.
const TROLLEY_HALF_WHEELBASE := 0.36
const TROLLEY_AXLE_HEIGHT := 0.06
const TROLLEY_WHEEL_RADIUS := 0.22
const TROLLEY_RIM_SEATING := 0.008

var links: Array[Dictionary] = []
var remote_deposit_dirty := false
var endpoints: Dictionary = {}  ## endpoint_id -> {id, role, kit_id, label, pos, anchor, yield}
var node_buffers: Dictionary = {}    ## eid -> Array[String] of discrete buffered crates
var source_timers: Dictionary = {}   ## eid -> float extraction timer
var crane_states: Dictionary = {}    ## crane_eid -> {angle, suspended_load, source_eid, target_eid, swing_progress, status}
var hauling_link_ids: Dictionary = {}  ## lid -> bool (exact ground-truth actively moving cableway links for spatial audio!)
var produced_total := 0
var deposited_manual_total := 0
var discarded_total := 0
var delivered_total := 0
var delivered_counts: Dictionary = {}
var last_delivery_text := ""
var last_delivery_clock := -99.0
var rain_transfer_events: Array[Dictionary] = []  ## Sheltered transfers completed during rain (Sprint 03 'The dry hook')

var _visual_root: Node3D
var _stockpile_root: Node3D
var _bollard_root: Node3D
var _preview_root: Node3D
var _crane_fx_root: Node3D
var _preview_segs: Array[MeshInstance3D] = []
var _link_nodes: Dictionary = {}  ## link_id -> {root, segs, pulleys, crate, lantern, p0, p1, sag}
var _stockpile_nodes: Dictionary = {} ## depot_eid -> Array[MeshInstance3D]
var _crane_visuals: Dictionary = {}   ## crane_eid -> {root, sling, crate, label}
var _pad_visuals: Dictionary = {}     ## site_eid -> Array[MeshInstance3D]
var _last_stock_count := -1
var _next_seq := 1
var _npr = null
var _bay_save = null
var _bay_node = null
var _bay_builder = null
var _last_outposts = null
var _sky_harbour = null
var _outpost_cycle_idx: Dictionary = {}

var _rope_mat: StandardMaterial3D
var _heavy_rope_mat: StandardMaterial3D
var _brass_mat: StandardMaterial3D
var _crate_mat: StandardMaterial3D
var _timber_mat: StandardMaterial3D
var _active_lamp_mat: StandardMaterial3D
var _idle_lamp_mat: StandardMaterial3D
var _preview_mat: StandardMaterial3D
var _preview_bad_mat: StandardMaterial3D

var _cyl_mesh: CylinderMesh
var _crate_mesh: BoxMesh
var _pulley_mesh: CylinderMesh
var _lamp_mesh: BoxMesh
var _bollard_post_mesh: CylinderMesh
var _bollard_ring_mesh: CylinderMesh

func setup(npr_pipeline) -> void:
	_npr = npr_pipeline
	_visual_root = Node3D.new()
	_visual_root.name = "LogisticsCables"
	add_child(_visual_root)
	_stockpile_root = Node3D.new()
	_stockpile_root.name = "DepotStockpiles"
	add_child(_stockpile_root)
	_bollard_root = Node3D.new()
	_bollard_root.name = "SalvageBollards"
	add_child(_bollard_root)
	_preview_root = Node3D.new()
	_preview_root.name = "RigPreview"
	add_child(_preview_root)
	_crane_fx_root = Node3D.new()
	_crane_fx_root.name = "CraneAndPadCargo"
	add_child(_crane_fx_root)

	_rope_mat = _std(Color("#947348"), 0.92)
	_heavy_rope_mat = _std(Color("#2a3138"), 0.48, 0.55)
	_brass_mat = _std(Palette.BRASS_BRIGHT, 0.34, 0.65)
	_crate_mat = _std(Color("#b68652"), 0.85)
	_timber_mat = _std(Palette.TIMBER.darkened(0.28), 0.92)
	_active_lamp_mat = _emissive(Palette.AMBER_GLOW, 1.55)
	_idle_lamp_mat = _emissive(Color("#ff4d2e"), 1.35)
	_preview_mat = _emissive(Color("#5ce8d4"), 1.2)
	_preview_bad_mat = _emissive(Color("#ff5238"), 1.35)

	_cyl_mesh = CylinderMesh.new()
	_cyl_mesh.top_radius = 0.055
	_cyl_mesh.bottom_radius = 0.055
	_cyl_mesh.height = 1.0
	_cyl_mesh.radial_segments = 6

	_crate_mesh = BoxMesh.new()
	_crate_mesh.size = Vector3(0.74, 0.56, 0.74)

	_pulley_mesh = CylinderMesh.new()
	_pulley_mesh.top_radius = 0.24
	_pulley_mesh.bottom_radius = 0.24
	_pulley_mesh.height = 0.14
	_pulley_mesh.radial_segments = 10

	_lamp_mesh = BoxMesh.new()
	_lamp_mesh.size = Vector3(0.24, 0.24, 0.24)

	_bollard_post_mesh = CylinderMesh.new()
	_bollard_post_mesh.top_radius = 0.18
	_bollard_post_mesh.bottom_radius = 0.22
	_bollard_post_mesh.height = 1.55
	_bollard_post_mesh.radial_segments = 8

	_bollard_ring_mesh = CylinderMesh.new()
	_bollard_ring_mesh.top_radius = 0.26
	_bollard_ring_mesh.bottom_radius = 0.26
	_bollard_ring_mesh.height = 0.14
	_bollard_ring_mesh.radial_segments = 10

	for _i in ROPE_SEGMENTS:
		var seg := MeshInstance3D.new()
		seg.mesh = _cyl_mesh
		seg.material_override = _preview_mat
		seg.visible = false
		_preview_root.add_child(seg)
		_preview_segs.append(seg)

func _std(col: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _emissive(col: Color, energy := 1.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m

static func _anchor_height_for(kit_id: String) -> float:
	match kit_id:
		"pylon_post": return 3.65
		"crane_davit": return 4.75
		"cliff_cargo_lift": return 4.85
		"brass_slip_winch": return 1.95
		"workbench_shed": return 2.95
		"covered_pier": return 3.15
		"fuel_pump_dock": return 2.85
		"watch_lantern_shack": return 3.25
		"warehouse_depot": return 3.45
		"market_hall": return 3.15
		"hangar_slip": return 3.85
		"outpost_beacon": return 5.85
		"airship_mast": return 48.0
		"cable_anchor_block": return 2.26
		"steel_truss_pylon": return 6.58
		"overhead_pulley": return 4.18
		"rope_drum_winch": return 2.38
		"stone_counterweight": return 4.68
		"modular_transfer_station": return 3.35
		"sawmill_station": return 3.25
		"foundry_furnace": return 3.65
		"ropeworks_loft": return 3.15
		"machine_workshop": return 3.25
		"biofuel_still": return 3.10
		"funicular_station": return 3.85
		"heavy_gantry_crane": return 5.56
		"skycar_drive_station": return 4.25
		_: return 2.2

static func _role_for_tags(tags: Array) -> String:
	if "workbench" in tags or "market_stall" in tags or "warehouse" in tags or "market" in tags or "fuel" in tags or "shelter" in tags:
		return "depot"
	# Pure power generators, flywheels & transmission shafts/belts/gearboxes are mechanical drive nodes, NEVER cableway endpoints!
	if "power_source" in tags or "flywheel" in tags or "axle" in tags or "bearing" in tags or "gearbox" in tags or "belt" in tags or "skycar_tower" in tags:
		return ""
	if "rig_node" in tags or "rig_mount" in tags or "crane" in tags or "lift" in tags or "winch" in tags:
		return "relay"
	return ""

func _max_span_for(id_a: String, id_b: String, heavy := false) -> float:
	if id_a.begins_with("outpost:") or id_b.begins_with("outpost:") or id_a.begins_with("remote:") or id_b.begins_with("remote:"):
		return BayFreight.HEAVY_LINK_MAX_REMOTE_SPAN_M if heavy else MAX_OUTPOST_SPAN_M
	var ka := str(endpoints.get(id_a, {}).get("kit_id", ""))
	var kb := str(endpoints.get(id_b, {}).get("kit_id", ""))
	var long_kits := ["outpost_beacon", "airship_mast", "mast_ground_pad", "steel_truss_pylon", "cable_anchor_block", "modular_transfer_station", "rope_drum_winch", "funicular_station", "heavy_gantry_crane"]
	if ka in long_kits or kb in long_kits:
		return BayFreight.HEAVY_LINK_MAX_REMOTE_SPAN_M if heavy else MAX_OUTPOST_SPAN_M
	return BayFreight.HEAVY_LINK_MAX_SPAN_M if heavy else MAX_SPAN_M

static func _is_crane_kit(kit_id: String) -> bool:
	return kit_id in ["crane_davit", "heavy_gantry_crane"]

static func _crane_reach_for(kit_id: String) -> float:
	return 22.0 if kit_id == "heavy_gantry_crane" else CRANE_SWING_RADIUS_M

static func _crane_speed_for(kit_id: String) -> float:
	return 1.45 if kit_id == "heavy_gantry_crane" else 1.0

func refresh_endpoints(bay_node, bay_builder, bay_outposts = null, save = null, sky_harbour = null) -> void:
	if bay_node != null:
		_bay_node = bay_node
	if bay_builder != null:
		_bay_builder = bay_builder
	if bay_outposts != null:
		_last_outposts = bay_outposts
	if save != null:
		_bay_save = save
	if sky_harbour != null:
		_sky_harbour = sky_harbour
	if _bay_save != null:
		BayEngineering.sync_frontier_sites(_bay_save)
	endpoints.clear()
	if _bollard_root != null:
		for c in _bollard_root.get_children():
			c.queue_free()
	if _bay_node != null:
		for sn in _bay_node.salvage_nodes:
			var eid := "node:" + str(sn["id"])
			var wpos: Vector3 = sn["world_pos"]
			var bollard_pos: Vector3 = wpos + Vector3(1.15, 0.0, 0.0)
			endpoints[eid] = {
				"id": eid,
				"role": "source",
				"kit_id": "salvage_node",
				"pile_id": str(sn["id"]),
				"label": str(sn["label"]),
				"pos": bollard_pos,
				"anchor": bollard_pos + Vector3(0.0, 1.45, 0.0),
				"yield": (sn["yield"] as Dictionary).duplicate(),
			}
			_spawn_bollard(bollard_pos)
		# Public Tide-Catch Rack renewable low-rate source bollard (prevents any finite-pile soft lock!)
		var rack_eid := "node:" + FirstLightBay.TIDE_RACK_ID
		var rack_bollard := FirstLightBay.TIDE_RACK_POS + Vector3(-1.75, 0.0, 0.0)
		endpoints[rack_eid] = {
			"id": rack_eid,
			"role": "source",
			"kit_id": "tide_rack",
			"pile_id": FirstLightBay.TIDE_RACK_ID,
			"is_tide_rack": true,
			"label": "Public Tide-Catch Rack",
			"pos": rack_bollard,
			"anchor": rack_bollard + Vector3(0.0, 1.55, 0.0),
			"yield": {"driftwood": 2, "scrap": 1},
		}
		_spawn_bollard(rack_bollard)
	if _bay_builder != null:
		for rec in _bay_builder.placed:
			var kp: Resource = KitCatalog.get_piece(str(rec["kit_id"]))
			if kp == null:
				continue
			var ppos: Vector3 = rec["pos"]
			if str(rec.get("state", "complete")) == "staged":
				var seid := "site:" + str(rec["id"])
				endpoints[seid] = {
					"id": seid,
					"role": "site",
					"piece_id": str(rec["id"]),
					"kit_id": str(kp.id),
					"label": "Site: %s" % str(kp.display_name),
					"pos": ppos,
					"anchor": ppos + Vector3(0.0, 2.35, 0.0),
					"yield": {},
					"pad_cap": PAD_BUFFER_CAP,
					"hp_ratio": 1.0,
				}
				continue
			var role := _role_for_tags(kp.function_tags)
			if role == "depot" and not BayEngineering.site_at_pos(ppos).is_empty():
				# Any depot/transfer piece built on a remote engineering site acts as a cableway relay (never teleports remote freight home)!
				role = "relay"
			if role.is_empty():
				continue
			var eid := "piece:" + str(rec["id"])
			var ah := _anchor_height_for(str(kp.id))
			var hp_ratio := clampf(float(rec.get("hp", kp.max_hp)) / float(maxi(1, kp.max_hp)), 0.0, 1.0)
			endpoints[eid] = {
				"id": eid,
				"role": role,
				"piece_id": str(rec["id"]),
				"kit_id": str(kp.id),
				"label": str(kp.display_name),
				"pos": ppos,
				"anchor": ppos + Vector3(0.0, ah, 0.0),
				"yield": {},
				"hp_ratio": hp_ratio,
			}
	var outp = bay_outposts if bay_outposts != null else _last_outposts
	var sv = save if save != null else _bay_save
	if outp != null and sv != null:
		for ep in outp.claimed_endpoints(sv):
			endpoints[str(ep["id"])] = ep
	# MA-1 / FM-2 · Register Remote & Claimed Frontier Site finite deposits as live BayLogistics source endpoints!
	if sv != null:
		BayEngineering.sync_frontier_sites(sv)
	for rs in BayEngineering.all_sites():
		var rsid := str(rs["id"])
		var dpos := BayEngineering.deposit_world_pos(rsid)
		var reid := "remote:" + rsid
		endpoints[reid] = {
			"id": reid,
			"role": "source",
			"kit_id": "remote_deposit",
			"site_id": rsid,
			"label": str(rs["deposit_label"]),
			"pos": dpos,
			"anchor": dpos + Vector3(0.0, 1.85, 0.0),
			"yield": (rs["deposit_yield"] as Dictionary).duplicate(),
		}
		_spawn_bollard(dpos + Vector3(-1.35, 0.0, 0.0))
	# LB-3 · Register Lanternmouth South Beaches finite Timber & Fishery endpoints when claimed!
	if sv != null and (LanternmouthTerrain.CHUNK_ID in sv.frontier_claims):
		for dep_id in LanternmouthController.SOUTH_DEPOSITS:
			var dspec: Dictionary = LanternmouthController.SOUTH_DEPOSITS[dep_id] as Dictionary
			var dwp := LanternmouthController.south_deposit_world_pos(str(dep_id))
			var deid := "remote:" + str(dep_id)
			endpoints[deid] = {
				"id": deid,
				"role": "source",
				"kit_id": "remote_deposit",
				"site_id": BayEngineering.frontier_site_id(LanternmouthTerrain.CHUNK_ID),
				"lm_deposit_id": str(dep_id),
				"label": str(dspec["label"]),
				"pos": dwp,
				"anchor": dwp + Vector3(0.0, 1.85, 0.0),
				"yield": (dspec["yield"] as Dictionary).duplicate(),
			}
			_spawn_bollard(dwp + Vector3(-1.35, 0.0, 0.0))
	# Sprint 08 · Register grounded First Light Airship Mast Ground Transfer Pad as a live BayLogistics source endpoint!
	# Always anchored to First Light's built Mast (never relocates when Sovereign Dawn switches to a remote berth!).
	if _bay_builder != null and _bay_builder.count_with_tag("airship_mast") >= 1:
		var pad_p := Vector3.ZERO
		if _sky_harbour != null:
			pad_p = _sky_harbour.first_light_pad_pos(_bay_builder)
		else:
			for mp_r in _bay_builder.pieces_with_tag("airship_mast"):
				var mp_v: Vector3 = mp_r["pos"] as Vector3
				if Vector2(mp_v.x, mp_v.z).length() < 4000.0:
					pad_p = mp_v + Vector3(-4.4, 0.0, 4.9)
					break
		if pad_p != Vector3.ZERO:
			endpoints["mast_pad:first_light"] = {
				"id": "mast_pad:first_light",
				"role": "source",
				"kit_id": "mast_ground_pad",
				"is_mast_pad": true,
				"label": "Mast Ground Transfer Pad",
				"pos": pad_p,
				"anchor": pad_p + Vector3(1.55, 2.05, 0.95),
				"yield": {"fittings": 1, "planks": 1},
				"pad_cap": BaySkyHarbour.PAD_CAP,
			}
	if _npr != null and _bollard_root != null:
		_npr.convert_subtree(_bollard_root)
	_ensure_buffers_for_endpoints()
	_rebuild_stockpiles()
	_rebuild_crane_and_pad_visuals()
	_prune_orphaned_links()
	recompute_network()

func _spawn_bollard(bollard_pos: Vector3) -> void:
	if _bollard_root == null:
		return
	var st := Node3D.new()
	st.position = bollard_pos
	_bollard_root.add_child(st)
	var post := MeshInstance3D.new()
	post.mesh = _bollard_post_mesh
	post.material_override = _timber_mat
	post.position = Vector3(0, 0.78, 0)
	st.add_child(post)
	var ring := MeshInstance3D.new()
	ring.mesh = _bollard_ring_mesh
	ring.material_override = _brass_mat
	ring.position = Vector3(0, 1.45, 0)
	st.add_child(ring)

## Single unified finite source extraction shared across cableways, slewing cranes, and salvage crew.
## Returns "" when depleted (ZERO phantom refills or duplicate extraction across hand/crew/cable!).
func consume_one_source_unit(sid: String, save) -> String:
	if save == null or not endpoints.has(sid):
		return ""
	var ep: Dictionary = endpoints[sid]
	if bool(ep.get("is_tide_rack", false)) or sid == "node:" + FirstLightBay.TIDE_RACK_ID:
		if save.tide_rack_stock.is_empty():
			return ""
		var mat := str(save.tide_rack_stock.pop_front())
		if _bay_node != null and _bay_node.has_method("sync_tide_rack_visuals"):
			_bay_node.sync_tide_rack_visuals(save.tide_rack_stock)
		return mat
	if bool(ep.get("is_mast_pad", false)) or sid == "mast_pad:first_light":
		if BaySkyHarbour.is_frontier_berth(str(BaySkyHarbour.ensure_state(save).get("berth_id", "first_light"))):
			return ""
		return BaySkyHarbour.pop_pad_crate(save)
	if sid.begins_with("outpost:"):
		var osid := sid.trim_prefix("outpost:")
		return BayOutposts.consume_one_unit(osid, save, ep.get("yield", {}) as Dictionary, _outpost_cycle_idx)
	if sid.begins_with("remote:"):
		var rsub := sid.trim_prefix("remote:")
		if LanternmouthController.SOUTH_DEPOSITS.has(rsub):
			return LanternmouthController.consume_zone_deposit_unit(save, rsub)
		return BayEngineering.consume_one_deposit_unit(save, rsub)
	if _bay_node == null:
		return ""
	var pile_id := str(ep.get("pile_id", sid.trim_prefix("node:")))
	for sn in _bay_node.salvage_nodes:
		if str(sn["id"]) != pile_id:
			continue
		if int(sn.get("charges", 0)) <= 0:
			return ""
		var units := FirstLightBay.pile_charge_units(sn.get("yield", {}) as Dictionary)
		if units.is_empty():
			return ""
		var partial := int(save.source_partial_spent.get(pile_id, 0))
		if partial >= units.size():
			partial = 0
		var mat := units[partial]
		partial += 1
		if partial >= units.size():
			sn["charges"] = maxi(0, int(sn["charges"]) - 1)
			save.salvage_spent[pile_id] = int(sn["max_charges"]) - int(sn["charges"])
			save.source_partial_spent.erase(pile_id)
			_bay_node.sync_salvage_pile(sn)
		else:
			save.source_partial_spent[pile_id] = partial
		return mat
	return ""

func source_remaining_units(sid: String, save) -> int:
	if save == null or not endpoints.has(sid):
		return 0
	var ep: Dictionary = endpoints[sid]
	if bool(ep.get("is_tide_rack", false)) or sid == "node:" + FirstLightBay.TIDE_RACK_ID:
		return save.tide_rack_stock.size()
	if bool(ep.get("is_mast_pad", false)) or sid == "mast_pad:first_light":
		if BaySkyHarbour.is_frontier_berth(str(BaySkyHarbour.ensure_state(save).get("berth_id", "first_light"))):
			return 0
		return BaySkyHarbour.pad_crate_count(save)
	if sid.begins_with("outpost:"):
		return BayOutposts.remaining_units(sid.trim_prefix("outpost:"), save)
	if sid.begins_with("remote:"):
		var rsub2 := sid.trim_prefix("remote:")
		if LanternmouthController.SOUTH_DEPOSITS.has(rsub2):
			return LanternmouthController.zone_deposit_charges_left(save, rsub2)
		return BayEngineering.deposit_charges_left(save, rsub2)
	if _bay_node == null:
		return 0
	var pile_id := str(ep.get("pile_id", sid.trim_prefix("node:")))
	for sn in _bay_node.salvage_nodes:
		if str(sn["id"]) != pile_id:
			continue
		var ch := int(sn.get("charges", 0))
		if ch <= 0:
			return 0
		var per_ch := FirstLightBay.pile_charge_units(sn.get("yield", {}) as Dictionary).size()
		var partial := int(save.source_partial_spent.get(pile_id, 0))
		return maxi(0, ch * per_ch - partial)
	return 0

func _ensure_buffers_for_endpoints() -> void:
	for eid in endpoints:
		if not node_buffers.has(eid):
			var init_arr: Array[String] = []
			node_buffers[eid] = init_arr
		if not source_timers.has(eid):
			# Ready to draw the first genuine finite unit on the first connected tick without phantom pre-seeding!
			source_timers[eid] = SOURCE_CADENCE_S
		var ep: Dictionary = endpoints[eid]
		if _is_crane_kit(str(ep.get("kit_id", ""))) and str(ep.get("role", "")) == "relay" and not crane_states.has(eid):
			crane_states[eid] = {
				"angle": 0.0,
				"suspended_load": "",
				"source_eid": "",
				"target_eid": "",
				"swing_progress": 0.0,
				"status": "IDLE",
			}
	for old_id in node_buffers.keys():
		if not endpoints.has(old_id):
			discarded_total += (node_buffers[old_id] as Array).size()
			node_buffers.erase(old_id)
			source_timers.erase(old_id)
	for cid in crane_states.keys():
		if not endpoints.has(cid):
			var cs: Dictionary = crane_states[cid]
			if not str(cs.get("suspended_load", "")).is_empty():
				discarded_total += 1
			crane_states.erase(cid)

func _rebuild_crane_and_pad_visuals() -> void:
	if _crane_fx_root == null:
		return
	for c in _crane_fx_root.get_children():
		c.queue_free()
	_crane_visuals.clear()
	_pad_visuals.clear()
	for eid in endpoints:
		var ep: Dictionary = endpoints[eid]
		var ckid := str(ep.get("kit_id", ""))
		if _is_crane_kit(ckid) and str(ep.get("role", "")) == "relay":
			var croot := Node3D.new()
			croot.name = "CraneHook_" + str(eid)
			var base_p: Vector3 = ep["pos"]
			croot.position = base_p
			_crane_fx_root.add_child(croot)
			var arm := Node3D.new()
			arm.name = "SwingArm"
			arm.position = Vector3(0.0, 5.45 if ckid == "heavy_gantry_crane" else 4.75, 0.0)
			croot.add_child(arm)
			var sling := MeshInstance3D.new()
			sling.mesh = _cyl_mesh
			sling.material_override = _rope_mat
			sling.scale = Vector3(0.85, 2.0, 0.85)
			sling.position = Vector3(0.0, -1.0, 2.25)
			sling.visible = false
			arm.add_child(sling)
			var cr := MeshInstance3D.new()
			cr.mesh = _crate_mesh
			cr.material_override = _crate_mat
			cr.position = Vector3(0.0, -2.15, 2.25)
			cr.visible = false
			arm.add_child(cr)
			var lbl := WorldSign.new()
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lbl.font_size = 20
			lbl.pixel_size = 0.010
			lbl.modulate = Color("#ffcf6e")
			lbl.outline_modulate = Color("#1c140e")
			lbl.outline_size = 6
			lbl.position = Vector3(0.0, 6.45, 0.0)
			lbl.visible = false
			croot.add_child(lbl)
			_crane_visuals[eid] = {"root": croot, "arm": arm, "sling": sling, "crate": cr, "label": lbl}
		elif str(ep.get("role", "")) == "site":
			var base_p2: Vector3 = ep["pos"]
			var proot := Node3D.new()
			proot.position = base_p2
			_crane_fx_root.add_child(proot)
			var arr: Array[MeshInstance3D] = []
			for pi in PAD_BUFFER_CAP:
				var pm := MeshInstance3D.new()
				pm.mesh = _crate_mesh
				pm.material_override = _crate_mat if (pi % 2 == 0) else _brass_mat
				pm.scale = Vector3(0.75, 0.72, 0.75)
				pm.position = Vector3(1.55 + float(pi % 2) * 0.62, 0.24 + float(pi / 2) * 0.44, -0.35 + float(pi / 2) * 0.15)
				pm.visible = false
				proot.add_child(pm)
				arr.append(pm)
			_pad_visuals[eid] = arr
	if _npr != null:
		_npr.convert_subtree(_crane_fx_root)

func _rebuild_stockpiles() -> void:
	if _stockpile_root == null:
		return
	for c in _stockpile_root.get_children():
		c.queue_free()
	_stockpile_nodes.clear()
	_last_stock_count = -1
	var cr_m := BoxMesh.new()
	cr_m.size = Vector3(0.58, 0.48, 0.58)
	for eid in endpoints:
		var ep: Dictionary = endpoints[eid]
		if str(ep.get("role", "")) != "depot":
			continue
		var base_p: Vector3 = ep["pos"]
		var crates: Array[MeshInstance3D] = []
		for ci in 12:
			var layer := ci / 4
			var idx := ci % 4
			var ox := -1.45 + float(idx % 2) * 0.66
			var oz := 1.45 + float(idx / 2) * 0.66
			var mi := MeshInstance3D.new()
			mi.mesh = cr_m
			mi.material_override = _crate_mat if (ci % 2 == 0) else _brass_mat
			mi.position = base_p + Vector3(ox, 0.25 + float(layer) * 0.50, oz)
			mi.rotation.y = float(ci) * 0.17
			mi.visible = false
			_stockpile_root.add_child(mi)
			crates.append(mi)
		_stockpile_nodes[eid] = crates
	if _npr != null:
		_npr.convert_subtree(_stockpile_root)

func _sync_stockpile_visuals(save) -> void:
	if save == null or _stockpile_nodes.is_empty():
		return
	var tot := 0
	for k in save.resources:
		tot += int(save.resources[k])
	var show_n := clampi(tot / 4, 0, 12)
	if show_n == _last_stock_count:
		return
	_last_stock_count = show_n
	for eid in _stockpile_nodes:
		var arr: Array = _stockpile_nodes[eid]
		for i in arr.size():
			(arr[i] as MeshInstance3D).visible = (i < show_n)

func total_buffered_and_in_transit() -> int:
	var n := 0
	for eid in node_buffers:
		n += (node_buffers[eid] as Array).size()
	for l in links:
		if not str(l.get("carrying", "")).is_empty():
			n += 1
		if not str(l.get("carrying_2", "")).is_empty():
			n += 1
	for cid in crane_states:
		if not str((crane_states[cid] as Dictionary).get("suspended_load", "")).is_empty():
			n += 1
	return n

func suspended_crane_count() -> int:
	var c := 0
	for cid in crane_states:
		if not str((crane_states[cid] as Dictionary).get("suspended_load", "")).is_empty():
			c += 1
	return c

func take_from_pad(site_eid: String) -> String:
	if not node_buffers.has(site_eid):
		return ""
	var buf: Array = node_buffers[site_eid]
	if buf.is_empty():
		return ""
	var mat := str(buf.pop_front())
	delivered_total += 1
	delivered_counts[mat] = int(delivered_counts.get(mat, 0)) + 1
	sync_to_save()
	return mat

func _is_powered_kit(kit_id: String) -> bool:
	return kit_id in ["crane_davit", "cliff_cargo_lift", "brass_slip_winch", "heavy_gantry_crane", "funicular_station"]

func _link_is_powered(l: Dictionary) -> bool:
	var up_ep: Dictionary = endpoints.get(str(l.get("from_id", "")), {})
	var dn_ep: Dictionary = endpoints.get(str(l.get("to_id", "")), {})
	return _is_powered_kit(str(up_ep.get("kit_id", ""))) or _is_powered_kit(str(dn_ep.get("kit_id", "")))

func _consume_capstan_token(save) -> bool:
	## Sprint 05 · Reserve 1 powered transfer token at lift start (1 sealed drum = 12 powered transfers).
	## Returns false if out of fuel, dropping cleanly to Hand-Crank Fallback (0.45x speed, never drops load).
	if save == null:
		return true
	if int(save.capstan_charges) > 0:
		save.capstan_charges = int(save.capstan_charges) - 1
		return true
	if int(save.fuel_drums) > 0:
		save.fuel_drums = int(save.fuel_drums) - 1
		save.capstan_charges = CAPSTAN_CHARGES_PER_DRUM - 1
		return true
	return false

func _refund_capstan_token(save) -> void:
	## Refund a reserved work token ONLY on a rollback before motion (progress <= 0.001).
	if save == null:
		return
	save.capstan_charges = int(save.capstan_charges) + 1
	if int(save.capstan_charges) > CAPSTAN_CHARGES_PER_DRUM:
		save.capstan_charges = int(save.capstan_charges) - CAPSTAN_CHARGES_PER_DRUM
		save.fuel_drums = mini(999, int(save.fuel_drums) + 1)

func _credit_item_home_or_rack(mat: String, save, rsite := "") -> bool:
	if save == null:
		return false
	if mat in ["fuel_drums", "fish_baskets"]:
		return BayIndustry._credit_local(save, rsite, mat, 1)
	var rk := mat if save.resources.has(mat) else "driftwood"
	if not rsite.is_empty():
		return bool(BayEngineering.deposit_crate_to_rack(save, rsite, rk, 1).get("ok", false))
	if int(save.resources[rk]) + 1 > 99999:
		return false
	save.resources[rk] = int(save.resources[rk]) + 1
	return true

func reclaim_endpoint_cargo(eid: String, save) -> Dictionary:
	var reclaimed: Dictionary = {}
	if save == null or eid.is_empty():
		return reclaimed
	if node_buffers.has(eid):
		var buf: Array = node_buffers[eid]
		while not buf.is_empty():
			var mat := str(buf.pop_front())
			var rk := mat if (mat in ["fuel_drums", "fish_baskets"] or save.resources.has(mat)) else "driftwood"
			_credit_item_home_or_rack(rk, save)
			delivered_total += 1
			delivered_counts[rk] = int(delivered_counts.get(rk, 0)) + 1
			reclaimed[rk] = int(reclaimed.get(rk, 0)) + 1
	if not reclaimed.is_empty():
		_sync_crane_and_pad_visuals()
		sync_stockpiles(save)
	return reclaimed

func reclaim_piece_cargo(piece_id: String, save) -> Dictionary:
	var reclaimed: Dictionary = {}
	if save == null:
		return reclaimed
	BayEngineering.sync_frontier_sites(save)
	for eid in ["piece:" + piece_id, "site:" + piece_id]:
		var rsite := ""
		if endpoints.has(eid):
			rsite = BayEngineering.site_at_pos(endpoints[eid]["pos"] as Vector3)
		if node_buffers.has(eid):
			var buf: Array = node_buffers[eid]
			var keep_buf: Array = []
			while not buf.is_empty():
				var mat := str(buf.pop_front())
				var rk := mat if (mat in ["fuel_drums", "fish_baskets"] or save.resources.has(mat)) else "driftwood"
				if not _credit_item_home_or_rack(rk, save, rsite):
					keep_buf.append(mat)
					continue
				delivered_total += 1
				delivered_counts[rk] = int(delivered_counts.get(rk, 0)) + 1
				reclaimed[rk] = int(reclaimed.get(rk, 0)) + 1
			if not keep_buf.is_empty():
				node_buffers[eid] = keep_buf
		if crane_states.has(eid):
			var cs: Dictionary = crane_states[eid]
			var sl := str(cs.get("suspended_load", ""))
			if not sl.is_empty():
				var rk2 := sl if (sl in ["fuel_drums", "fish_baskets"] or save.resources.has(sl)) else "driftwood"
				var deposited_ok := _credit_item_home_or_rack(rk2, save, rsite)
				if deposited_ok:
					delivered_total += 1
					delivered_counts[rk2] = int(delivered_counts.get(rk2, 0)) + 1
					reclaimed[rk2] = int(reclaimed.get(rk2, 0)) + 1
					if bool(cs.get("powered_token", false)) and float(cs.get("swing_progress", 0.0)) <= 0.001:
						_refund_capstan_token(save)
					cs["suspended_load"] = ""
					cs["swing_progress"] = 0.0
					cs["powered_token"] = false
					cs["status"] = "IDLE"
	if not reclaimed.is_empty():
		_sync_crane_and_pad_visuals()
		_sync_stockpile_visuals(save)
		sync_to_save()
	return reclaimed

func nearest_held_crane(world_pos: Vector3, reach := 6.2) -> Dictionary:
	var best := {}
	var best_d := reach
	for cid in crane_states:
		var cs: Dictionary = crane_states[cid]
		var sl := str(cs.get("suspended_load", ""))
		if sl.is_empty() or not endpoints.has(cid):
			continue
		var cpos: Vector3 = endpoints[cid]["pos"]
		if absf(cpos.y - world_pos.y) > 3.5:
			continue
		var d := Vector2(cpos.x - world_pos.x, cpos.z - world_pos.z).length()
		if d < best_d:
			best_d = d
			best = {"eid": cid, "load": sl, "status": str(cs.get("status", "")), "label": str(endpoints[cid].get("label", "Crane"))}
	return best

func retrieve_suspended_load(crane_eid: String, save) -> Dictionary:
	if save == null or not crane_states.has(crane_eid):
		return {"ok": false, "reason": "No crane hook load nearby"}
	BayEngineering.sync_frontier_sites(save)
	var cs: Dictionary = crane_states[crane_eid]
	var sl := str(cs.get("suspended_load", ""))
	if sl.is_empty():
		return {"ok": false, "reason": "Crane hook is empty"}
	var rk := sl if (sl in ["fuel_drums", "fish_baskets"] or save.resources.has(sl)) else "driftwood"
	var rsite_c := BayEngineering.site_at_pos(endpoints[crane_eid]["pos"] as Vector3) if endpoints.has(crane_eid) else ""
	if not _credit_item_home_or_rack(rk, save, rsite_c):
		var msg_fail := "Remote Staging Rack / docked vessel is full." if not rsite_c.is_empty() else "First Light storage is full (%s cap reached)." % rk.replace("_", " ").capitalize()
		return {"ok": false, "reason": msg_fail}
	delivered_total += 1
	delivered_counts[rk] = int(delivered_counts.get(rk, 0)) + 1
	if bool(cs.get("powered_token", false)) and float(cs.get("swing_progress", 0.0)) <= 0.001:
		_refund_capstan_token(save)
	cs["suspended_load"] = ""
	cs["swing_progress"] = 0.0
	cs["powered_token"] = false
	cs["status"] = "IDLE"
	_sync_crane_and_pad_visuals()
	_sync_stockpile_visuals(save)
	sync_to_save()
	return {"ok": true, "mat": rk, "msg": "Lowered & retrieved +1 %s from crane hook!" % rk.capitalize()}

func preview_span_info(from_id: String, to_pos: Vector3) -> Dictionary:
	if from_id.is_empty() or not endpoints.has(from_id):
		return {}
	var ep: Dictionary = endpoints[from_id]
	var a0: Vector3 = ep["anchor"]
	var target_ep := nearest_endpoint(to_pos, ENDPOINT_REACH_M)
	var to_id := ""
	var to_lbl := ""
	var a1 := to_pos
	if not target_ep.is_empty() and str(target_ep["id"]) != from_id:
		to_id = str(target_ep["id"])
		to_lbl = str(target_ep.get("label", to_id))
		a1 = target_ep["anchor"]
	var dist := a0.distance_to(a1)
	var max_span := _max_span_for(from_id, to_id)
	var sag := clampf(dist * 0.048, 0.45, 7.5)
	var mid_pt := (a0 + a1) * 0.5 - Vector3(0.0, sag, 0.0)
	var surf_y := maxf(0.0, FirstLightBay.walkable_floor(mid_pt))
	var clear_m := mid_pt.y - surf_y
	var clr_a := NavBeacons.check_corridor_clearance(a0, mid_pt)
	var clr_b := NavBeacons.check_corridor_clearance(mid_pt, a1)
	var clr_ok := bool(clr_a.get("ok", true)) and bool(clr_b.get("ok", true))
	var clr_reason := str(clr_a.get("reason", "")) if not bool(clr_a.get("ok", true)) else (str(clr_b.get("reason", "")) if not bool(clr_b.get("ok", true)) else "")
	var buf_arr: Array = node_buffers.get(from_id, [])
	var next_crate := str(buf_arr[0]).capitalize() if not buf_arr.is_empty() else ""
	if next_crate.is_empty() and str(ep.get("role", "")) == "source":
		var sy: Dictionary = ep.get("yield", {})
		if not sy.is_empty():
			next_crate = str(sy.keys()[0]).capitalize()
	return {
		"from_label": str(ep.get("label", from_id)),
		"to_label": to_lbl,
		"to_anchor": a1,
		"next_crate": next_crate,
		"dist": dist,
		"max_span": max_span,
		"sag": sag,
		"clearance": clear_m,
		"corridor_reason": clr_reason,
		"valid": dist <= max_span and dist >= 1.2 and clr_ok,
		"buffer_used": buf_arr.size(),
		"buffer_cap": int(ep.get("pad_cap", NODE_BUFFER_CAP)),
	}

func span_seconds(l: Dictionary) -> float:
	var fid := str(l.get("from_id", ""))
	var tid := str(l.get("to_id", ""))
	if endpoints.has(fid) and endpoints.has(tid):
		var d: float = (endpoints[fid]["anchor"] as Vector3).distance_to(endpoints[tid]["anchor"] as Vector3)
		return clampf(1.8 + d * 0.045, 2.2, 8.5)
	return CYCLE_SECONDS

func sync_stockpiles(save) -> void:
	if save != null:
		BayEngineering.sync_frontier_sites(save)
	_sync_stockpile_visuals(save)

func has_any_link(eid: String) -> bool:
	for l in links:
		if str(l["from_id"]) == eid or str(l["to_id"]) == eid:
			return true
	return false

func deposit_manual_crate(world_pos: Vector3, res_id: String, amount: int, save, reach := 6.0) -> Dictionary:
	var best_depot := {}
	var best_depot_d := reach
	var best_hopper := {}
	var best_hopper_d := reach
	for eid_k in endpoints:
		var cand: Dictionary = endpoints[eid_k]
		var p: Vector3 = cand["pos"]
		if absf(p.y - world_pos.y) > 4.5:
			continue
		var d := Vector2(p.x - world_pos.x, p.z - world_pos.z).length()
		if d >= reach:
			continue
		var r := str(cand.get("role", ""))
		if str(cand.get("kit_id", "")) in ["skycar_drive_station", "skycar_anchor_tower"]:
			continue
		if r == "depot" and d < best_depot_d:
			best_depot_d = d
			best_depot = cand
		elif (r == "relay" or (r == "source" and has_any_link(str(eid_k)))) and d < best_hopper_d:
			best_hopper_d = d
			best_hopper = cand
	var ep: Dictionary = best_depot if not best_depot.is_empty() else best_hopper
	if ep.is_empty():
		return {"ok": false, "reason": "No Workbench, Warehouse, or Rigging Hopper nearby"}
	var eid := str(ep["id"])
	var role := str(ep.get("role", ""))
	var rk := res_id if (save != null and save.resources.has(res_id)) else "driftwood"
	var amt := maxi(1, amount)
	if role == "depot":
		if save != null:
			save.resources[rk] = mini(99999, int(save.resources[rk]) + amt)
		delivered_total += amt
		deposited_manual_total += amt
		delivered_counts[rk] = int(delivered_counts.get(rk, 0)) + amt
		_sync_stockpile_visuals(save)
		return {"ok": true, "mode": "depot", "label": str(ep["label"]), "msg": "Deposited +%d %s directly into %s stockpile!" % [amt, rk.capitalize(), str(ep["label"])]}
	if not node_buffers.has(eid):
		node_buffers[eid] = []
	var buf: Array = node_buffers[eid]
	var added := 0
	for _i in amt:
		if buf.size() < NODE_BUFFER_CAP:
			buf.append(rk)
			added += 1
			deposited_manual_total += 1
	if added == 0:
		return {"ok": false, "reason": "%s hopper buffer full (%d/%d)" % [str(ep["label"]), buf.size(), NODE_BUFFER_CAP]}
	recompute_network()
	sync_to_save()
	return {"ok": true, "mode": "hopper", "label": str(ep["label"]), "msg": "Loaded +%d %s crate%s into %s rigging hopper!" % [added, rk.capitalize(), "s" if added > 1 else "", str(ep["label"])]}

func deposit_manual_crate_bundle(world_pos: Vector3, bundle: Dictionary, save, reach := 6.0) -> Dictionary:
	var best_depot := {}
	var best_depot_d := reach
	var best_hopper := {}
	var best_hopper_d := reach
	for eid_k in endpoints:
		var cand: Dictionary = endpoints[eid_k]
		var p: Vector3 = cand["pos"]
		if absf(p.y - world_pos.y) > 4.5:
			continue
		var d := Vector2(p.x - world_pos.x, p.z - world_pos.z).length()
		if d >= reach:
			continue
		var r := str(cand.get("role", ""))
		if str(cand.get("kit_id", "")) in ["skycar_drive_station", "skycar_anchor_tower"]:
			continue
		if r == "depot" and d < best_depot_d:
			best_depot_d = d
			best_depot = cand
		elif (r == "relay" or (r == "source" and has_any_link(str(eid_k)))) and d < best_hopper_d:
			best_hopper_d = d
			best_hopper = cand
	var ep: Dictionary = best_depot if not best_depot.is_empty() else best_hopper
	if ep.is_empty():
		return {"ok": false, "reason": "No Workbench, Warehouse, or Rigging Hopper nearby"}
	var eid := str(ep["id"])
	var role := str(ep.get("role", ""))
	var parts: Array[String] = []
	if role == "depot":
		var tot_amt := 0
		for k in bundle:
			var rk := str(k)
			var amt := maxi(0, int(bundle[k]))
			if amt <= 0 or (save != null and not save.resources.has(rk)):
				continue
			if save != null:
				save.resources[rk] = mini(99999, int(save.resources[rk]) + amt)
			delivered_total += amt
			deposited_manual_total += amt
			delivered_counts[rk] = int(delivered_counts.get(rk, 0)) + amt
			tot_amt += amt
			parts.append("+%d %s" % [amt, rk.capitalize()])
		if tot_amt <= 0:
			return {"ok": false, "reason": "Empty crate bundle"}
		_sync_stockpile_visuals(save)
		return {"ok": true, "mode": "depot", "label": str(ep["label"]), "msg": "Deposited %s into %s stockpile!" % [", ".join(parts), str(ep["label"])]}
	if not node_buffers.has(eid):
		node_buffers[eid] = []
	var buf: Array = node_buffers[eid]
	var need_slots := 0
	for k_chk in bundle:
		var q_chk := maxi(0, int(bundle[k_chk]))
		if q_chk > 0 and (save == null or save.resources.has(str(k_chk))):
			need_slots += q_chk
	if buf.size() + need_slots > NODE_BUFFER_CAP:
		return {"ok": false, "reason": "%s hopper buffer needs %d free slot(s) (%d/%d used)" % [str(ep["label"]), need_slots, buf.size(), NODE_BUFFER_CAP]}
	var added_tot := 0
	for k2 in bundle:
		var rk2 := str(k2)
		var amt2 := maxi(0, int(bundle[k2]))
		if amt2 <= 0 or (save != null and not save.resources.has(rk2)):
			continue
		var sub_added := 0
		for _i in amt2:
			if buf.size() < NODE_BUFFER_CAP:
				buf.append(rk2)
				added_tot += 1
				sub_added += 1
				deposited_manual_total += 1
		if sub_added > 0:
			parts.append("+%d %s" % [sub_added, rk2.capitalize()])
	if added_tot == 0:
		return {"ok": false, "reason": "%s hopper buffer full (%d/%d)" % [str(ep["label"]), buf.size(), NODE_BUFFER_CAP]}
	recompute_network()
	sync_to_save()
	return {"ok": true, "mode": "hopper", "label": str(ep["label"]), "msg": "Loaded %s into %s rigging hopper!" % [", ".join(parts), str(ep["label"])]}

func _prune_orphaned_links() -> void:
	var kept: Array[Dictionary] = []
	for l in links:
		if endpoints.has(str(l["from_id"])) and endpoints.has(str(l["to_id"])):
			kept.append(l)
		else:
			if not str(l.get("carrying", "")).is_empty():
				discarded_total += 1
			if not str(l.get("carrying_2", "")).is_empty():
				discarded_total += 1
			BayFreight.prune_commissioned_link(_bay_save, str(l.get("id", "")))
	if kept.size() != links.size():
		links = kept
		sync_to_save()
		_rebuild_visuals()

func load_from_save(save, bay_node, bay_builder, bay_outposts = null, sky_harbour = null) -> void:
	_bay_save = save
	if sky_harbour != null:
		_sky_harbour = sky_harbour
	links.clear()
	node_buffers.clear()
	source_timers.clear()
	crane_states.clear()
	_outpost_cycle_idx.clear()
	produced_total = 0
	deposited_manual_total = 0
	discarded_total = 0
	delivered_total = 0
	delivered_counts.clear()
	last_delivery_text = ""
	last_delivery_clock = -99.0
	_next_seq = 1
	if save != null and save.get("node_buffers") is Dictionary and not (save.node_buffers as Dictionary).is_empty():
		for eid in save.node_buffers:
			var copied: Array[String] = []
			for it in save.node_buffers[eid]:
				copied.append(str(it))
				produced_total += 1
			node_buffers[str(eid)] = copied
	if save != null and save.get("crane_states") is Dictionary:
		for cid in save.crane_states:
			var raw_cs = save.crane_states[cid]
			if raw_cs is Dictionary:
				var sl := str(raw_cs.get("suspended_load", ""))
				var sp_r := clampf(float(raw_cs.get("swing_progress", 0.0)), 0.0, 1.0)
				crane_states[str(cid)] = {
					"angle": float(raw_cs.get("angle", 0.0)),
					"suspended_load": sl,
					"source_eid": str(raw_cs.get("source_eid", "")),
					"target_eid": str(raw_cs.get("target_eid", "")),
					"swing_progress": sp_r,
					"powered_token": bool(raw_cs.get("powered_token", false)) if not sl.is_empty() else false,
					"status": ("PAD FULL · HOOK HELD" if sp_r >= 0.99 else "SWINGING") if not sl.is_empty() else "IDLE",
				}
				if not sl.is_empty():
					produced_total += 1
	refresh_endpoints(bay_node, bay_builder, bay_outposts, save, sky_harbour)
	if save != null:
		for raw_l in save.rig_links:
			var lid := str(raw_l["id"])
			var fid := str(raw_l["from_id"])
			var tid := str(raw_l["to_id"])
			if endpoints.has(fid) and endpoints.has(tid) and fid != tid:
				var cargo := str(raw_l.get("carrying", ""))
				var is_hvy := bool(raw_l.get("heavy", false))
				var cargo2 := str(raw_l.get("carrying_2", "")) if is_hvy else ""
				links.append({
					"id": lid,
					"from_id": fid,
					"to_id": tid,
					"progress": clampf(float(raw_l.get("progress", 0.0)), 0.0, 1.0),
					"active": false,
					"flow_forward": true,
					"haul_res": "driftwood",
					"carrying": cargo,
					"heavy": is_hvy,
					"heavy_paid_site": str(raw_l.get("heavy_paid_site", "")) if is_hvy else "",
					"upgraded_from_spool": bool(raw_l.get("upgraded_from_spool", false)) if is_hvy else false,
					"carrying_2": cargo2,
					"progress_2": clampf(float(raw_l.get("progress_2", 0.0)), 0.0, 1.0) if not cargo2.is_empty() else 0.0,
					"powered_token": bool(raw_l.get("powered_token", false)) if not cargo.is_empty() else false,
					"powered_token_2": bool(raw_l.get("powered_token_2", false)) if (is_hvy and not cargo2.is_empty()) else false,
					"idle_reason": "",
				})
				if not cargo.is_empty():
					produced_total += 1
				if not cargo2.is_empty():
					produced_total += 1
				if lid.begins_with("rig_"):
					_next_seq = maxi(_next_seq, int(lid.trim_prefix("rig_")) + 1)
	recompute_network()
	_rebuild_visuals()
	_sync_stockpile_visuals(save)
	_sync_crane_and_pad_visuals()

func sync_to_save() -> void:
	if _bay_save == null:
		return
	var arr: Array = []
	for l in links:
		var entry := {
			"id": str(l["id"]),
			"from_id": str(l["from_id"]),
			"to_id": str(l["to_id"]),
			"progress": float(roundi(float(l.get("progress", 0.0)) * 1000.0)) / 1000.0,
			"carrying": str(l.get("carrying", "")),
			"powered_token": bool(l.get("powered_token", false)) if not str(l.get("carrying", "")).is_empty() else false,
		}
		if bool(l.get("heavy", false)):
			entry["heavy"] = true
			entry["heavy_paid_site"] = str(l.get("heavy_paid_site", ""))
			entry["upgraded_from_spool"] = bool(l.get("upgraded_from_spool", false))
			entry["carrying_2"] = str(l.get("carrying_2", ""))
			entry["progress_2"] = float(roundi(float(l.get("progress_2", 0.0)) * 1000.0)) / 1000.0 if not str(l.get("carrying_2", "")).is_empty() else 0.0
			entry["powered_token_2"] = bool(l.get("powered_token_2", false)) if not str(l.get("carrying_2", "")).is_empty() else false
		arr.append(entry)
	_bay_save.rig_links = arr
	var nb_out: Dictionary = {}
	for eid in node_buffers:
		var buf: Array = node_buffers[eid]
		nb_out[str(eid)] = buf.duplicate()
	_bay_save.node_buffers = nb_out
	var cs_out: Dictionary = {}
	for cid in crane_states:
		var cs: Dictionary = crane_states[cid]
		cs_out[str(cid)] = {
			"angle": snappedf(float(cs.get("angle", 0.0)), 0.001),
			"suspended_load": str(cs.get("suspended_load", "")),
			"target_eid": str(cs.get("target_eid", "")),
			"swing_progress": float(roundi(float(cs.get("swing_progress", 0.0)) * 1000.0)) / 1000.0,
			"powered_token": bool(cs.get("powered_token", false)) if not str(cs.get("suspended_load", "")).is_empty() else false,
		}
	_bay_save.crane_states = cs_out

func nearest_endpoint(world_pos: Vector3, reach := ENDPOINT_REACH_M, v_tol := 4.8) -> Dictionary:
	var best := {}
	var best_d := 99999.0
	for eid in endpoints:
		var ep: Dictionary = endpoints[eid]
		var p: Vector3 = ep["pos"]
		var anc: Vector3 = ep.get("anchor", p)
		var dy := minf(absf(p.y - world_pos.y), absf(anc.y - world_pos.y))
		if dy > v_tol:
			continue
		var d := Vector2(p.x - world_pos.x, p.z - world_pos.z).length()
		var kid := str(ep.get("kit_id", ""))
		var limit := maxf(reach, 9.5) if (kid == "outpost_site" or kid == "outpost_beacon") else reach
		if d < limit and d < best_d:
			best_d = d
			best = ep
	return best

## Returns the closest rideable aerial cableway zip-line starting near `world_pos`.
func nearest_zipline_from(world_pos: Vector3, reach := 7.2) -> Dictionary:
	var best := {}
	var best_d := reach
	for l in links:
		var fid := str(l["from_id"])
		var tid := str(l["to_id"])
		if not endpoints.has(fid) or not endpoints.has(tid):
			continue
		var ep_a: Dictionary = endpoints[fid]
		var ep_b: Dictionary = endpoints[tid]
		for pair in [[ep_a, ep_b], [ep_b, ep_a]]:
			var src: Dictionary = pair[0]
			var dst: Dictionary = pair[1]
			var sp: Vector3 = src["pos"]
			var dp: Vector3 = dst["pos"]
			if absf(sp.y - world_pos.y) > 4.8:
				continue
			var d := Vector2(sp.x - world_pos.x, sp.z - world_pos.z).length()
			var lim := maxf(reach, 9.5) if str(src.get("kit_id", "")) in ["outpost_site", "outpost_beacon"] else reach
			if d < lim and d < best_d:
				best_d = d
				var dist := sp.distance_to(dp)
				var dur := clampf(dist / 18.0, 1.1, 7.5)
				var to_land := dp
				var horiz := Vector3(sp.x - dp.x, 0.0, sp.z - dp.z)
				if horiz.length() > 3.0:
					to_land = dp + horiz.normalized() * 1.4
				var src_anc: Vector3 = src.get("anchor", sp + Vector3(0.0, 2.2, 0.0))
				var dst_anc: Vector3 = dst.get("anchor", dp + Vector3(0.0, 2.2, 0.0))
				var sag_m := clampf(dist * 0.055, 1.0, 5.5)
				best = {
					"link_id": str(l["id"]),
					"from_id": str(src["id"]),
					"to_id": str(dst["id"]),
					"from_pos": src_anc - Vector3(0.0, 2.18, 0.0),
					"to_pos": dst_anc - Vector3(0.0, 2.18, 0.0),
					"land_pos": to_land,
					"sag": sag_m,
					"to_label": str(dst["label"]),
					"dist": dist,
					"duration": dur,
				}
	return best

func has_link(id_a: String, id_b: String) -> bool:
	for l in links:
		var f := str(l["from_id"])
		var t := str(l["to_id"])
		if (f == id_a and t == id_b) or (f == id_b and t == id_a):
			return true
	return false

func can_link(id_a: String, id_b: String, save, free_author := false, use_heavy := false) -> Dictionary:
	if id_a.is_empty() or id_b.is_empty() or id_a == id_b:
		return {"ok": false, "reason": "Pick a second rigging endpoint"}
	if not endpoints.has(id_a) or not endpoints.has(id_b):
		return {"ok": false, "reason": "Endpoint missing"}
	if str(endpoints[id_a].get("kit_id", "")) in ["skycar_drive_station", "skycar_anchor_tower"] or str(endpoints[id_b].get("kit_id", "")) in ["skycar_drive_station", "skycar_anchor_tower"]:
		return {"ok": false, "reason": "Skycar infrastructure only links to another Skycar Drive Station [R]!"}
	if has_link(id_a, id_b):
		return {"ok": false, "reason": "Line already strung between those anchors"}
	var pa: Vector3 = endpoints[id_a]["anchor"]
	var pb: Vector3 = endpoints[id_b]["anchor"]
	var dist := pa.distance_to(pb)
	var max_span := _max_span_for(id_a, id_b, use_heavy)
	if dist > max_span:
		return {"ok": false, "reason": "Span too long (%.0f / %.0f m)" % [dist, max_span]}
	var sag_chk := clampf(dist * 0.048, 0.45, 7.5)
	var mid_chk := (pa + pb) * 0.5 - Vector3(0.0, sag_chk, 0.0)
	var clr1 := NavBeacons.check_corridor_clearance(pa, mid_chk)
	if not bool(clr1.get("ok", true)):
		return clr1
	var clr2 := NavBeacons.check_corridor_clearance(mid_chk, pb)
	if not bool(clr2.get("ok", true)):
		return clr2
	if not free_author:
		if save != null:
			BayEngineering.sync_frontier_sites(save)
		if use_heavy:
			var rsite_h := BayEngineering.site_at_pos(endpoints[id_a]["pos"] as Vector3)
			if rsite_h.is_empty():
				rsite_h = BayEngineering.site_at_pos(endpoints[id_b]["pos"] as Vector3)
			var avail_rc := int(BayEngineering.rack_items(save, rsite_h).get("reinforced_cable", 0)) if not rsite_h.is_empty() else (int(save.resources.get("reinforced_cable", 0)) if save != null else 0)
			if avail_rc < 1:
				return {"ok": false, "reason": "Need 1 Reinforced Cable locally (braid at Ropeworks Loft)"}
		elif save == null or int(save.cable_spools) < 1:
			return {"ok": false, "reason": "Need 1 Cable Spool (craft at Workbench [4])"}
	return {"ok": true, "dist": dist, "reason": ""}

func add_link(id_a: String, id_b: String, save, free_author := false, use_heavy := false) -> Dictionary:
	_bay_save = save
	var chk := can_link(id_a, id_b, save, free_author, use_heavy)
	if not bool(chk["ok"]):
		return chk
	var heavy_site := ""
	if not free_author and save != null:
		BayEngineering.sync_frontier_sites(save)
		if use_heavy:
			var rsite_h := BayEngineering.site_at_pos(endpoints[id_a]["pos"] as Vector3)
			if rsite_h.is_empty():
				rsite_h = BayEngineering.site_at_pos(endpoints[id_b]["pos"] as Vector3)
			if not rsite_h.is_empty():
				BayEngineering.debit_rack(save, rsite_h, {"reinforced_cable": 1})
			else:
				save.resources["reinforced_cable"] = maxi(0, int(save.resources.get("reinforced_cable", 0)) - 1)
			heavy_site = rsite_h
		else:
			save.cable_spools = maxi(0, int(save.cable_spools) - 1)
	var lid := "rig_%d" % _next_seq
	_next_seq += 1
	var link := {
		"id": lid,
		"from_id": id_a,
		"to_id": id_b,
		"progress": 0.0,
		"active": false,
		"flow_forward": true,
		"haul_res": "driftwood",
		"carrying": "",
		"heavy": use_heavy,
		"heavy_paid_site": heavy_site,
		"upgraded_from_spool": false,
		"carrying_2": "",
		"progress_2": 0.0,
		"powered_token": false,
		"powered_token_2": false,
		"idle_reason": "",
	}
	links.append(link)
	recompute_network()
	sync_to_save()
	_rebuild_visuals()
	return {"ok": true, "link": link}

func _link_cargo_site(l: Dictionary) -> String:
	var up_id := str(l["from_id"]) if bool(l.get("flow_forward", true)) else str(l["to_id"])
	if endpoints.has(up_id):
		return BayEngineering.site_at_pos(endpoints[up_id]["pos"] as Vector3)
	return ""

func link_refund_items_by_site(l: Dictionary, save) -> Dictionary:
	var out: Dictionary = {}
	if save == null:
		return out
	var csite := _link_cargo_site(l)
	for ck in ["carrying", "carrying_2"]:
		var carry_u := str(l.get(ck, ""))
		if carry_u.is_empty():
			continue
		var rk_u := carry_u if (carry_u in ["fuel_drums", "fish_baskets"] or save.resources.has(carry_u)) else "driftwood"
		if not out.has(csite):
			out[csite] = {}
		out[csite][rk_u] = int((out[csite] as Dictionary).get(rk_u, 0)) + 1
	if bool(l.get("heavy", false)):
		var hsite := str(l.get("heavy_paid_site", ""))
		if not out.has(hsite):
			out[hsite] = {}
		out[hsite]["reinforced_cable"] = int((out[hsite] as Dictionary).get("reinforced_cable", 0)) + 1
		if bool(l.get("upgraded_from_spool", false)):
			out[hsite]["fittings"] = int((out[hsite] as Dictionary).get("fittings", 0)) + 1
	return out

func can_refund_link(l: Dictionary, save) -> Dictionary:
	if save == null:
		return {"ok": true, "reason": ""}
	var by_site := link_refund_items_by_site(l, save)
	for sid in by_site:
		if not BayIndustry.can_credit_items(save, str(sid), by_site[sid] as Dictionary):
			var sname := ("%s Staging Rack" % str(BayEngineering.site_by_id(str(sid)).get("short", str(sid)))) if not str(sid).is_empty() else "First Light stores"
			return {"ok": false, "reason": "%s lacks space for cableway cargo/hardware refund — unload first." % sname}
	return {"ok": true, "reason": ""}

static func _site_for_eid_static(eid: String, builder) -> String:
	if eid.begins_with("remote:"):
		var rsub := eid.trim_prefix("remote:")
		if LanternmouthController.SOUTH_DEPOSITS.has(rsub):
			return BayEngineering.frontier_site_id(LanternmouthTerrain.CHUNK_ID)
		return rsub
	if builder != null and (eid.begins_with("piece:") or eid.begins_with("site:")):
		var pid := eid.trim_prefix("piece:").trim_prefix("site:")
		var rec: Dictionary = builder.find_piece(pid)
		if not rec.is_empty():
			return BayEngineering.site_at_pos(rec["pos"] as Vector3)
	return ""

static func pending_links_items_by_site(save, pid: String, builder = null) -> Dictionary:
	var out: Dictionary = {}
	if save == null:
		return out
	var target_p := "piece:" + pid
	var target_s := "site:" + pid
	for raw_l in save.rig_links:
		if not (raw_l is Dictionary):
			continue
		var l: Dictionary = raw_l
		var fid := str(l.get("from_id", ""))
		var tid := str(l.get("to_id", ""))
		if fid != target_p and tid != target_p and fid != target_s and tid != target_s:
			continue
		var csite := ""
		if fid.begins_with("site:"):
			csite = _site_for_eid_static(tid, builder)
		elif tid.begins_with("site:"):
			csite = _site_for_eid_static(fid, builder)
		else:
			csite = _site_for_eid_static(fid, builder)
			if csite.is_empty():
				csite = _site_for_eid_static(tid, builder)
		for ck in ["carrying", "carrying_2"]:
			var carry_u := str(l.get(ck, ""))
			if carry_u.is_empty():
				continue
			var rk_u := carry_u if (carry_u in ["fuel_drums", "fish_baskets"] or save.resources.has(carry_u)) else "driftwood"
			if not out.has(csite):
				out[csite] = {}
			out[csite][rk_u] = int((out[csite] as Dictionary).get(rk_u, 0)) + 1
		if bool(l.get("heavy", false)):
			var hsite := str(l.get("heavy_paid_site", ""))
			if not out.has(hsite):
				out[hsite] = {}
			out[hsite]["reinforced_cable"] = int((out[hsite] as Dictionary).get("reinforced_cable", 0)) + 1
			if bool(l.get("upgraded_from_spool", false)):
				out[hsite]["fittings"] = int((out[hsite] as Dictionary).get("fittings", 0)) + 1
	return out

func _refund_removed_link_cargo(l: Dictionary, save, free_author: bool) -> void:
	var csite := _link_cargo_site(l)
	for slot_pair in [["carrying", "progress", "powered_token"], ["carrying_2", "progress_2", "powered_token_2"]]:
		var carry_u := str(l.get(slot_pair[0], ""))
		if carry_u.is_empty():
			continue
		if _link_is_powered(l) and bool(l.get(slot_pair[2], false)) and float(l.get(slot_pair[1], 0.0)) <= 0.001:
			_refund_capstan_token(save)
		if not free_author and save != null:
			var rk_u := carry_u if (carry_u in ["fuel_drums", "fish_baskets"] or save.resources.has(carry_u)) else "driftwood"
			if _credit_item_home_or_rack(rk_u, save, csite):
				delivered_total += 1
				delivered_counts[rk_u] = int(delivered_counts.get(rk_u, 0)) + 1
			else:
				discarded_total += 1
		else:
			discarded_total += 1
	if not free_author and save != null and bool(l.get("heavy", false)):
		var hsite := str(l.get("heavy_paid_site", ""))
		_credit_item_home_or_rack("reinforced_cable", save, hsite)
		if bool(l.get("upgraded_from_spool", false)):
			_credit_item_home_or_rack("fittings", save, hsite)
	BayFreight.prune_commissioned_link(save, str(l.get("id", "")))

func unlink_nearest(world_pos: Vector3, reach: float, save, free_author := false) -> Dictionary:
	if save != null:
		BayEngineering.sync_frontier_sites(save)
	var ep := nearest_endpoint(world_pos, reach)
	if ep.is_empty():
		return {"ok": false, "reason": "No rigging endpoint nearby"}
	var eid := str(ep["id"])
	for i in range(links.size() - 1, -1, -1):
		var l: Dictionary = links[i]
		if str(l["from_id"]) == eid or str(l["to_id"]) == eid:
			if not free_author and save != null:
				var chk_r := can_refund_link(l, save)
				if not bool(chk_r.get("ok", true)):
					return chk_r
			var label := "%s <-> %s" % [
				str(endpoints.get(str(l["from_id"]), {}).get("label", "?")),
				str(endpoints.get(str(l["to_id"]), {}).get("label", "?")),
			]
			var was_heavy := bool(l.get("heavy", false))
			var was_upg_spool := bool(l.get("upgraded_from_spool", false))
			_refund_removed_link_cargo(l, save, free_author)
			links.remove_at(i)
			if not free_author and save != null and (not was_heavy or was_upg_spool):
				save.cable_spools = mini(999, int(save.cable_spools) + 1)
			recompute_network()
			sync_to_save()
			_rebuild_visuals()
			return {"ok": true, "label": label, "heavy": was_heavy, "upgraded_from_spool": was_upg_spool}
	return {"ok": false, "reason": "No cable attached to %s" % str(ep["label"])}

func remove_links_for_endpoint(eid: String, save, free_author := false) -> int:
	if eid.is_empty():
		return 0
	var removed := 0
	var spool_refunds := 0
	for i in range(links.size() - 1, -1, -1):
		var l: Dictionary = links[i]
		if str(l["from_id"]) == eid or str(l["to_id"]) == eid:
			_refund_removed_link_cargo(l, save, free_author)
			if not bool(l.get("heavy", false)) or bool(l.get("upgraded_from_spool", false)):
				spool_refunds += 1
			links.remove_at(i)
			removed += 1
	if removed > 0:
		if not free_author and save != null and spool_refunds > 0:
			save.cable_spools = mini(999, int(save.cable_spools) + spool_refunds)
		recompute_network()
		sync_to_save()
		_rebuild_visuals()
	return removed

func remove_links_for_piece(piece_id: String, save, free_author := false) -> int:
	var target_p := "piece:" + piece_id
	var target_s := "site:" + piece_id
	var removed := 0
	var spool_refunds_p := 0
	for i in range(links.size() - 1, -1, -1):
		var l: Dictionary = links[i]
		var fid := str(l["from_id"])
		var tid := str(l["to_id"])
		if fid == target_p or tid == target_p or fid == target_s or tid == target_s:
			_refund_removed_link_cargo(l, save, free_author)
			if not bool(l.get("heavy", false)) or bool(l.get("upgraded_from_spool", false)):
				spool_refunds_p += 1
			links.remove_at(i)
			removed += 1
	if removed > 0:
		if not free_author and save != null and spool_refunds_p > 0:
			save.cable_spools = mini(999, int(save.cable_spools) + spool_refunds_p)
		recompute_network()
		sync_to_save()
		_rebuild_visuals()
	return removed

func _crane_has_swing_sink(cid: String) -> bool:
	if not endpoints.has(cid):
		return false
	var cep: Dictionary = endpoints[cid]
	var ckid := str(cep.get("kit_id", ""))
	if not _is_crane_kit(ckid) or str(cep.get("role", "")) != "relay":
		return false
	var cpos: Vector3 = cep["pos"]
	var reach_c := _crane_reach_for(ckid)
	for tid in endpoints:
		if tid == cid:
			continue
		var tep: Dictionary = endpoints[tid]
		var tr := str(tep.get("role", ""))
		if tr == "site" or tr == "depot" or (ckid == "heavy_gantry_crane" and str(tep.get("kit_id", "")) == "funicular_station"):
			var tp: Vector3 = tep["pos"]
			if absf(tp.y - cpos.y) <= 6.5 and Vector2(tp.x - cpos.x, tp.z - cpos.z).length() <= reach_c:
				return true
	return false

func _station_recipe_spec(eid: String) -> Dictionary:
	var ep: Dictionary = endpoints.get(eid, {})
	var kid := str(ep.get("kit_id", ""))
	if not BayIndustry.is_station_kit(kid):
		return {}
	var pid := str(ep.get("piece_id", ""))
	var rid := BayIndustry.default_recipe_for(kid)
	if _bay_save != null and _bay_save.industry_stations is Dictionary and (_bay_save.industry_stations as Dictionary).has(pid):
		rid = str((_bay_save.industry_stations[pid] as Dictionary).get("recipe_id", rid))
	return BayIndustry.RECIPES.get(rid, {}) as Dictionary

func _station_link_forward(u: String, v: String) -> bool:
	var ru := _station_recipe_spec(u)
	var rv := _station_recipe_spec(v)
	var u_outs: Dictionary = ru.get("outputs", {}) as Dictionary
	var v_ins: Dictionary = rv.get("inputs", {}) as Dictionary
	for k in u_outs:
		if v_ins.has(k):
			return true
	var v_outs: Dictionary = rv.get("outputs", {}) as Dictionary
	var u_ins: Dictionary = ru.get("inputs", {}) as Dictionary
	for k in v_outs:
		if u_ins.has(k):
			return false
	return true

func recompute_network() -> void:
	var adj: Dictionary = {}
	var cargo_nodes := {}
	for l in links:
		var u := str(l["from_id"])
		var v := str(l["to_id"])
		if not adj.has(u): adj[u] = []
		if not adj.has(v): adj[v] = []
		(adj[u] as Array).append(v)
		(adj[v] as Array).append(u)
		if not str(l.get("carrying", "")).is_empty() or not str(l.get("carrying_2", "")).is_empty():
			cargo_nodes[u] = true

	var seen: Dictionary = {}
	var comp_info: Dictionary = {}
	for start_id in adj:
		if seen.has(start_id):
			continue
		var q: Array = [start_id]
		seen[start_id] = true
		var nodes: Array = []
		var sources: Array = []
		var depots: Array = []
		var stations: Array = []
		var funiculars: Array = []
		var qi := 0
		while qi < q.size():
			var cur: String = str(q[qi])
			qi += 1
			nodes.append(cur)
			var ep: Dictionary = endpoints.get(cur, {})
			var role := str(ep.get("role", ""))
			if role == "source":
				sources.append(cur)
			elif role == "depot" or role == "site" or _crane_has_swing_sink(cur):
				depots.append(cur)
			elif str(ep.get("kit_id", "")) == "funicular_station" and _bay_save != null and not BayFreight.incline_for_piece(str(ep.get("piece_id", "")), _bay_save).is_empty():
				funiculars.append(cur)
			if BayIndustry.is_station_kit(str(ep.get("kit_id", ""))):
				stations.append(cur)
			for nb in adj.get(cur, []):
				if not seen.has(nb):
					seen[nb] = true
					q.append(nb)

		var eff_sources := sources.duplicate()
		var eff_depots := depots.duplicate()
		var station_chain := false
		if not funiculars.is_empty():
			if eff_sources.is_empty() and not eff_depots.is_empty():
				for fn in funiculars:
					eff_sources.append(fn)
			elif eff_depots.is_empty() and not eff_sources.is_empty():
				for fn in funiculars:
					eff_depots.append(fn)
			elif eff_sources.is_empty() and eff_depots.is_empty() and not stations.is_empty():
				var vein_fed := false
				for fn in funiculars:
					var fpid := str(endpoints.get(str(fn), {}).get("piece_id", ""))
					if BayFreight.incline_has_source_vein(fpid, _bay_save, _bay_builder, self):
						vein_fed = true
						break
				if vein_fed:
					for fn in funiculars:
						eff_sources.append(fn)
					for st_f in stations:
						eff_depots.append(st_f)
				else:
					for st_f in stations:
						eff_sources.append(st_f)
					for fn in funiculars:
						eff_depots.append(fn)
		if not stations.is_empty():
			if eff_sources.is_empty() and not eff_depots.is_empty():
				for st_n in stations:
					eff_sources.append(st_n)
			elif eff_depots.is_empty() and not eff_sources.is_empty():
				for st_n in stations:
					eff_depots.append(st_n)
			elif eff_sources.is_empty() and eff_depots.is_empty() and stations.size() >= 2:
				station_chain = true
				# Classify producer -> consumer stations so multi-hop chains (StationA -> Pylon -> StationB) orient cleanly via BFS!
				var prod_set: Dictionary = {}
				var cons_set: Dictionary = {}
				for sa in stations:
					var ra := _station_recipe_spec(str(sa))
					var oa: Dictionary = ra.get("outputs", {}) as Dictionary
					for sb in stations:
						if str(sa) == str(sb):
							continue
						var rb := _station_recipe_spec(str(sb))
						var ib_s: Dictionary = rb.get("inputs", {}) as Dictionary
						for ok_m in oa:
							if ib_s.has(ok_m):
								prod_set[str(sa)] = true
								cons_set[str(sb)] = true
								break
				for pk_s in prod_set:
					if not cons_set.has(pk_s):
						eff_sources.append(pk_s)
				for ck_s in cons_set:
					if not prod_set.has(ck_s):
						eff_depots.append(ck_s)
				if eff_sources.is_empty():
					for pk_s2 in prod_set:
						eff_sources.append(pk_s2)
				if eff_depots.is_empty():
					for ck_s2 in cons_set:
						eff_depots.append(ck_s2)
		var dist_src := _bfs_distances(eff_sources, adj)
		var dist_dep := _bfs_distances(eff_depots, adj)
		var has_hopper_cargo := false
		for n in nodes:
			var nr := str(endpoints.get(n, {}).get("role", ""))
			if cargo_nodes.has(n) or (nr != "depot" and nr != "site" and not (node_buffers.get(n, []) as Array).is_empty()):
				has_hopper_cargo = true
				break
		var hauls: bool = station_chain or (not eff_depots.is_empty() and (not eff_sources.is_empty() or has_hopper_cargo))
		var res_pick := "driftwood"
		if not sources.is_empty():
			var y: Dictionary = endpoints[sources[0]].get("yield", {})
			if y.has("scrap"):
				res_pick = "scrap"
			elif y.has("brass"):
				res_pick = "brass"
			elif y.has("driftwood"):
				res_pick = "driftwood"
		for n in nodes:
			comp_info[n] = {
				"hauls": hauls,
				"has_source": not eff_sources.is_empty() or station_chain,
				"has_depot": not eff_depots.is_empty() or station_chain,
				"station_chain": station_chain,
				"has_chain_bfs": station_chain and not eff_sources.is_empty() and not eff_depots.is_empty(),
				"dist_src": dist_src,
				"dist_dep": dist_dep,
				"res": res_pick,
			}

	for l in links:
		var u := str(l["from_id"])
		var v := str(l["to_id"])
		var ci: Dictionary = comp_info.get(u, {})
		if bool(ci.get("hauls", false)):
			l["active"] = true
			l["idle_reason"] = ""
			var u_st := BayIndustry.is_station_kit(str(endpoints.get(u, {}).get("kit_id", "")))
			var v_st := BayIndustry.is_station_kit(str(endpoints.get(v, {}).get("kit_id", "")))
			if (u_st and v_st) or (bool(ci.get("station_chain", false)) and not bool(ci.get("has_chain_bfs", false))):
				l["flow_forward"] = _station_link_forward(u, v)
			else:
				var ddep: Dictionary = ci.get("dist_dep", {})
				var dsrc: Dictionary = ci.get("dist_src", {})
				var ddu := int(ddep.get(u, 99))
				var ddv := int(ddep.get(v, 99))
				if ddu != ddv:
					l["flow_forward"] = ddu > ddv
				else:
					l["flow_forward"] = int(dsrc.get(u, 99)) <= int(dsrc.get(v, 99))
			var src_ep: Dictionary = endpoints.get(u if l["flow_forward"] else v, {})
			var sy: Dictionary = src_ep.get("yield", {})
			if not sy.is_empty():
				l["haul_res"] = str(sy.keys()[0])
			else:
				l["haul_res"] = str(ci.get("res", "driftwood"))
		else:
			l["active"] = false
			l["status"] = "NO DEPOT ROUTE" if not bool(ci.get("has_depot", false)) else "STARVED"
			if not bool(ci.get("has_source", false)) and not bool(ci.get("has_depot", false)):
				l["idle_reason"] = "Connect Salvage Node <-> Workbench/Pier"
			elif not bool(ci.get("has_source", false)):
				l["idle_reason"] = "Missing Salvage Node link"
			else:
				l["idle_reason"] = "Missing Workbench/Depot link"

func _bfs_distances(seeds: Array, adj: Dictionary) -> Dictionary:
	var dist := {}
	var q: Array = []
	for s in seeds:
		dist[s] = 0
		q.append(s)
	var i := 0
	while i < q.size():
		var u := str(q[i])
		i += 1
		var du := int(dist[u])
		for v in adj.get(u, []):
			if not dist.has(v):
				dist[v] = du + 1
				q.append(v)
	return dist

func rebuild_visuals() -> void:
	_rebuild_visuals()

func _rebuild_visuals() -> void:
	if _visual_root == null:
		return
	for c in _visual_root.get_children():
		c.queue_free()
	_link_nodes.clear()

	for l in links:
		var fid := str(l["from_id"])
		var tid := str(l["to_id"])
		if not endpoints.has(fid) or not endpoints.has(tid):
			continue
		var p0: Vector3 = endpoints[fid]["anchor"]
		var p1: Vector3 = endpoints[tid]["anchor"]
		var span := p0.distance_to(p1)
		var sag := clampf(span * 0.048, 0.45, 7.5)

		var root := Node3D.new()
		root.name = "RigCable_" + str(l["id"])
		_visual_root.add_child(root)

		var is_heavy_l := bool(l.get("heavy", false))
		var midpoint := p0.lerp(p1, 0.5)
		var frontier_span := Vector2(midpoint.x, midpoint.z).length() >= 4000.0
		var segs: Array[MeshInstance3D] = []
		if frontier_span:
			_build_frontier_cable(root, p0, p1, sag, is_heavy_l)
		else:
			for _s in ROPE_SEGMENTS:
				var sm := MeshInstance3D.new()
				sm.mesh = _cyl_mesh
				sm.material_override = _heavy_rope_mat if is_heavy_l else _rope_mat
				root.add_child(sm)
				segs.append(sm)

		var pulleys: Array[MeshInstance3D] = []
		var lanterns: Array[MeshInstance3D] = []
		var active_b := bool(l.get("active", false))
		for endp in [p0, p1]:
			var pul := MeshInstance3D.new()
			pul.mesh = _pulley_mesh
			pul.material_override = _brass_mat
			pul.position = endp
			root.add_child(pul)
			pulleys.append(pul)
			var lmp := MeshInstance3D.new()
			lmp.mesh = _lamp_mesh
			lmp.material_override = _active_lamp_mat if active_b else _idle_lamp_mat
			lmp.position = endp + Vector3(0.0, 0.32, 0.0)
			root.add_child(lmp)
			lanterns.append(lmp)

		var crate := Node3D.new()
		crate.name = "CableTrolleyMount"
		if not _add_trolley_carriage(crate):
			var c_box := MeshInstance3D.new()
			c_box.mesh = _crate_mesh
			c_box.material_override = _crate_mat
			c_box.position = Vector3(0.0, -0.52, 0.0)
			crate.add_child(c_box)
			var sling := MeshInstance3D.new()
			sling.mesh = _cyl_mesh
			sling.material_override = _rope_mat
			sling.scale = Vector3(0.7, 0.48, 0.7)
			sling.position = Vector3(0.0, -0.22, 0.0)
			crate.add_child(sling)
		crate.visible = active_b
		root.add_child(crate)

		var crate2: Node3D = null
		if is_heavy_l:
			crate2 = Node3D.new()
			crate2.name = "CableTrolleyMount2"
			if not _add_trolley_carriage(crate2):
				var c2_box := MeshInstance3D.new()
				c2_box.mesh = _crate_mesh
				c2_box.material_override = _brass_mat
				c2_box.position = Vector3(0.0, -0.52, 0.0)
				crate2.add_child(c2_box)
			crate2.visible = false
			root.add_child(crate2)

		_link_nodes[str(l["id"])] = {
			"root": root,
			"segs": segs,
			"pulleys": pulleys,
			"lanterns": lanterns,
			"crate": crate,
			"crate_2": crate2,
			"heavy": is_heavy_l,
			"frontier_span": frontier_span,
			"rope_radius": _cable_radius(is_heavy_l, frontier_span),
			"half_wheelbase_t": minf(0.5, TROLLEY_HALF_WHEELBASE / maxf(span, 0.001)),
			"p0": p0,
			"p1": p1,
			"sag": sag,
		}
	if _npr != null and _visual_root != null:
		_npr.convert_subtree(_visual_root)

func _cable_radius(heavy: bool, frontier: bool) -> float:
	if frontier:
		return FRONTIER_HEAVY_ROPE_RADIUS if heavy else FRONTIER_ROPE_RADIUS
	return _cyl_mesh.top_radius * (HEAVY_ROPE_SCALE if heavy else 1.0)

func _add_trolley_carriage(mount: Node3D) -> bool:
	var carriage := KitVisuals.build_hero_prop("cable_trolley")
	if carriage == null:
		return false
	carriage.name = "CableTrolleyGLB"
	mount.add_child(carriage)
	var suspension := Node3D.new()
	suspension.name = "Suspension"
	suspension.position.y = -0.18 # Top of the hanger stem, inside the carriage bar.
	var hanging_parts := carriage.get_children()
	carriage.add_child(suspension)
	for node in hanging_parts:
		var part := node as Node3D
		if part.name.begins_with("HangerStem") or part.name.begins_with("SlingRope") \
				or part.name.begins_with("CargoCrate") or part.name.begins_with("Crate"):
			part.owner = null
			part.reparent(suspension, false)
			part.position -= suspension.position
	return true

func _trolley_cable_point(visual: Dictionary, u: float) -> Vector3:
	var frontier: bool = visual["frontier_span"]
	var count := FRONTIER_ROPE_SEGMENTS if frontier else ROPE_SEGMENTS
	var index := mini(floori(u * count), count - 1)
	var weight := u * count - index
	if frontier:
		var p0: Vector3 = visual["p0"]
		var p1: Vector3 = visual["p1"]
		var sag: float = visual["sag"]
		var a := _frontier_catenary(p0, p1, sag, float(index) / count)
		var b := _frontier_catenary(p0, p1, sag, float(index + 1) / count)
		return a.lerp(b, weight)
	var segment: MeshInstance3D = visual["segs"][index]
	return segment.position + segment.basis.y * (weight - 0.5)

func _pose_trolley(mount: Node3D, visual: Dictionary, u: float, clock: float, phase: float) -> void:
	var span: Vector3 = visual["p1"] - visual["p0"]
	var heading := Vector3(span.x, 0.0, span.z).normalized()
	var yaw := atan2(heading.x, heading.z)
	var swing := Vector3(sin(clock * 2.2 + phase) * 0.08, yaw, cos(clock * 1.9 + phase) * 0.06)
	var suspension := mount.get_node_or_null("CableTrolleyGLB/Suspension") as Node3D
	if suspension == null:
		mount.position = _trolley_cable_point(visual, u)
		mount.rotation = swing
		return

	# Straddle progress with the wheelbase and seat the frame on the rendered cable.
	# Keep both wheels inside the span while the load is at an end pulley.
	var half_base: float = visual["half_wheelbase_t"]
	var center := clampf(u, half_base, 1.0 - half_base)
	var a := _trolley_cable_point(visual, center - half_base)
	var b := _trolley_cable_point(visual, center + half_base)
	var tangent := (b - a).normalized()
	if tangent.is_zero_approx():
		return
	var right := Vector3.UP.cross(tangent).normalized()
	if right.is_zero_approx():
		right = Vector3.RIGHT
	var normal := tangent.cross(right).normalized()
	var clearance: float = visual["rope_radius"] + TROLLEY_WHEEL_RADIUS - TROLLEY_RIM_SEATING
	mount.transform = Transform3D(Basis(right, normal, tangent),
		a.lerp(b, 0.5) + normal * (clearance - TROLLEY_AXLE_HEIGHT))
	# Freight hangs from the bar and can swing independently of the seated wheels.
	suspension.basis = mount.basis.transposed() * Basis.from_euler(swing)

static func _frontier_catenary(p0: Vector3, p1: Vector3, sag: float, t: float) -> Vector3:
	var point := p0.lerp(p1, t)
	var run := Vector2(p1.x - p0.x, p1.z - p0.z).length()
	if run < 0.1 or t <= 0.0 or t >= 1.0:
		return point
	# Solve the horizontal origin from the rise between the two anchors.
	# The span-squared estimate of a gives the desired sag for shallow spans.
	var a := maxf(run * 0.6, run * run / (8.0 * sag))
	var half := run / (2.0 * a)
	var tilt := asinh((p1.y - p0.y) / (2.0 * a * sinh(half)))
	point.y = p0.y + a * (cosh(run * t / a - half + tilt) - cosh(tilt - half))
	return point

func _build_frontier_cable(root: Node3D, p0: Vector3, p1: Vector3, sag: float, heavy: bool) -> void:
	var cable := CylinderMesh.new()
	cable.top_radius = _cable_radius(heavy, true)
	cable.bottom_radius = cable.top_radius
	cable.radial_segments = 7
	cable.height = 1.0
	var lengths := MultiMesh.new()
	lengths.transform_format = MultiMesh.TRANSFORM_3D
	lengths.mesh = cable
	lengths.instance_count = FRONTIER_ROPE_SEGMENTS
	var last := p0
	for i in FRONTIER_ROPE_SEGMENTS:
		var t := float(i + 1) / FRONTIER_ROPE_SEGMENTS
		var point := _frontier_catenary(p0, p1, sag, t)
		var beam := _span_transform(last, point)
		# Overlap the joins slightly so grazing light never exposes a slit.
		beam.basis.y *= 1.012
		lengths.set_instance_transform(i, beam)
		last = point
	var visual := MultiMeshInstance3D.new()
	visual.name = "FrontierSteelCatenary"
	visual.multimesh = lengths
	var steel := _std(Color("#515453"), 0.65, 0.32)
	visual.material_override = steel
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(visual)

func _curve_point(p0: Vector3, p1: Vector3, sag: float, t: float, clock: float) -> Vector3:
	var p := p0.lerp(p1, t)
	var arch := 4.0 * t * (1.0 - t)
	p.y -= sag * arch
	p.x += sin(clock * 1.45 + t * PI) * 0.09 * arch
	return p

func _place_span(seg: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	seg.visible = a.distance_squared_to(b) >= 0.0001
	if seg.visible:
		seg.transform = _span_transform(a, b)

static func _span_transform(a: Vector3, b: Vector3) -> Transform3D:
	var dir := b - a
	var up := dir.normalized()
	var ref := Vector3.FORWARD if absf(up.dot(Vector3.UP)) > 0.9 else Vector3.UP
	var right := up.cross(ref).normalized()
	var fwd := right.cross(up).normalized()
	return Transform3D(Basis(right, dir, fwd), a.lerp(b, 0.5))

func sync_endpoint_health(bay_builder) -> void:
	if bay_builder == null:
		return
	for rec in bay_builder.placed:
		var eid := "piece:" + str(rec["id"])
		if not endpoints.has(eid):
			continue
		var kp: Resource = KitCatalog.get_piece(str(rec["kit_id"]))
		if kp == null:
			continue
		(endpoints[eid] as Dictionary)["hp_ratio"] = clampf(float(rec.get("hp", kp.max_hp)) / float(maxi(1, kp.max_hp)), 0.0, 1.0)

func _has_active_outgoing_depot_link(eid: String) -> bool:
	for l in links:
		if not bool(l.get("active", false)):
			continue
		var up_id := str(l["from_id"] if bool(l.get("flow_forward", true)) else l["to_id"])
		var dn_id := str(l["to_id"] if bool(l.get("flow_forward", true)) else l["from_id"])
		if up_id == eid and str(endpoints.get(dn_id, {}).get("role", "")) in ["depot", "site"]:
			return true
	return false

func _deliver_to_site_or_pad(carry: String, dn_id: String, dn_ep: Dictionary, save, clock: float, builder) -> Dictionary:
	var pid := str(dn_ep.get("piece_id", dn_id.trim_prefix("site:")))
	if builder != null:
		var rec: Dictionary = builder.find_piece(pid)
		if not rec.is_empty() and builder.site_accepts_resource(rec, carry):
			var d_res: Dictionary = builder.deliver_to_site(pid, carry, save, 1)
			if bool(d_res.get("ok", false)):
				delivered_total += 1
				delivered_counts[carry] = int(delivered_counts.get(carry, 0)) + 1
				last_delivery_text = "+1 %s -> %s" % [carry.capitalize().replace("_", " "), str(dn_ep.get("label", "Site"))]
				last_delivery_clock = clock
				return {"ok": true, "mode": "site"}
	var dn_buf: Array = node_buffers.get(dn_id, [])
	var cap := int(dn_ep.get("pad_cap", PAD_BUFFER_CAP))
	if dn_buf.size() < cap:
		dn_buf.append(carry)
		node_buffers[dn_id] = dn_buf
		return {"ok": true, "mode": "pad"}
	return {"ok": false, "mode": "pad_full"}

func _endpoint_shelter_method(eid: String, builder, save = null) -> String:
	if not endpoints.has(eid):
		return ""
	var ep: Dictionary = endpoints[eid]
	var kid := str(ep.get("kit_id", ""))
	if kid == "cliff_cargo_lift":
		return "cliff_lift"
	if kid == "covered_pier":
		return "covered_davit"
	if builder != null:
		var eff_save = save if save != null else _bay_save
		var sh_rad := COVERED_SHELTER_RADIUS_M * (1.35 if (eff_save != null and ("covered_pier" in eff_save.unlocked_blueprints)) else 1.0)
		var p: Vector3 = ep["pos"]
		for rec in builder.placed:
			if str(rec.get("state", "complete")) != "complete":
				continue
			if str(rec.get("kit_id", "")) != "covered_pier":
				continue
			var cp: Vector3 = rec["pos"]
			if absf(cp.y - p.y) <= 4.2 and Vector2(cp.x - p.x, cp.z - p.z).length() <= sh_rad:
				return "covered_davit"
	return ""

func has_sheltered_active_transfer(builder) -> bool:
	for l in links:
		if not bool(l.get("active", false)):
			continue
		if not _endpoint_shelter_method(str(l["from_id"]), builder).is_empty() or not _endpoint_shelter_method(str(l["to_id"]), builder).is_empty():
			return true
	for cid in crane_states:
		if not _endpoint_shelter_method(str(cid), builder).is_empty():
			return true
	return false

var _last_exposed_rain_cranes := 0
var _last_hand_crank_cranes := 0

func _step_cranes(dt: float, clock: float, save, stationed_map: Dictionary, builder, rain_intensity := 0.0, quieted_eids := {}, power_net = null) -> int:
	var held_count := 0
	_last_exposed_rain_cranes = 0
	_last_hand_crank_cranes = 0
	var raining := rain_intensity > 0.25
	for cid in crane_states:
		if not endpoints.has(cid):
			continue
		var cep: Dictionary = endpoints[cid]
		var cpos: Vector3 = cep["pos"]
		var cs: Dictionary = crane_states[cid]
		if quieted_eids.has(cid):
			cs["status"] = "QUIETED · 2 MISSED SHIFTS"
			if not str(cs.get("suspended_load", "")).is_empty():
				held_count += 1
			continue
		var c_pid := str(cep.get("piece_id", ""))
		var c_pw: Dictionary = power_net.query_machine_power(c_pid) if (power_net != null and not c_pid.is_empty()) else {"connected": false}
		var c_net_conn := bool(c_pw.get("connected", false))
		var c_net_running := bool(c_pw.get("powered", false)) or bool(c_pw.get("overloaded", false))
		if c_net_conn and bool(c_pw.get("jammed", false)):
			cs["status"] = "JAMMED · OVERLOAD"
			if not str(cs.get("suspended_load", "")).is_empty():
				held_count += 1
			continue
		var c_pw_st := str(c_pw.get("status", "NO POWER"))
		var c_calm_creep := c_net_conn and (not c_net_running) and (not bool(c_pw.get("manual_override", false))) and c_pw_st == "CALM WIND"
		if c_net_conn and not c_net_running and not bool(c_pw.get("manual_override", false)) and not c_calm_creep:
			cs["status"] = "%s · [F] HAND CRANK" % c_pw_st
			if not str(cs.get("suspended_load", "")).is_empty():
				held_count += 1
			continue
		var hp_r := float(cep.get("hp_ratio", 1.0))
		var dmg_m := 0.5 if hp_r < 0.5 else 1.0
		var ckid_s := str(cep.get("kit_id", ""))
		var reach_c := _crane_reach_for(ckid_s)
		var crane_spd_m := _crane_speed_for(ckid_s)
		var staff_m := 1.0 + float(stationed_map.get(cid, 0.0))
		var shelter_m := _endpoint_shelter_method(cid, builder, save)
		var rain_m := 1.0 if (not raining or not shelter_m.is_empty()) else RAIN_EXPOSED_SPEED_MULT
		var sl := str(cs.get("suspended_load", ""))

		# Find best nearby site (prioritised!), unlinked depot, or (for Heavy Gantry) funicular transfer station within reach!
		var best_target := ""
		var best_target_score := -1.0
		var skip_depot := _has_active_outgoing_depot_link(cid)
		for tid in endpoints:
			if tid == cid:
				continue
			var tep: Dictionary = endpoints[tid]
			var tr := str(tep.get("role", ""))
			var is_gantry_funic := (ckid_s == "heavy_gantry_crane" and str(tep.get("kit_id", "")) == "funicular_station")
			if tr != "site" and (tr != "depot" or skip_depot) and not is_gantry_funic:
				continue
			var tpos: Vector3 = tep["pos"]
			if absf(tpos.y - cpos.y) > 6.5:
				continue
			var d := Vector2(tpos.x - cpos.x, tpos.z - cpos.z).length()
			if d > reach_c:
				continue
			var sc := (200.0 if tr == "site" else (100.0 if tr == "depot" else 70.0)) - d
			if sc > best_target_score:
				best_target_score = sc
				best_target = tid

		if sl.is_empty():
			if best_target.is_empty():
				cs["status"] = "IDLE"
				continue
			# Pick a crate from crane's own buffer first, or an adjacent source/relay buffer within swing reach
			var pick_src := ""
			var own_buf: Array = node_buffers.get(cid, [])
			if not own_buf.is_empty():
				pick_src = cid
			else:
				var best_sd := reach_c
				for sid in endpoints:
					if sid == cid or sid == best_target:
						continue
					var sep: Dictionary = endpoints[sid]
					var sr := str(sep.get("role", ""))
					if sr != "source" and sr != "relay":
						continue
					var sbuf: Array = node_buffers.get(sid, [])
					if sbuf.is_empty():
						continue
					var sp: Vector3 = sep["pos"]
					if absf(sp.y - cpos.y) > 6.5:
						continue
					var sd := Vector2(sp.x - cpos.x, sp.z - cpos.z).length()
					if sd < best_sd:
						best_sd = sd
						pick_src = sid
			if not pick_src.is_empty():
				var sbuf2: Array = node_buffers[pick_src]
				var mat := str(sbuf2.pop_front())
				var tok_c := false if c_net_conn else _consume_capstan_token(save)
				cs["suspended_load"] = mat
				cs["source_eid"] = pick_src
				cs["target_eid"] = best_target
				cs["swing_progress"] = 0.0
				cs["powered_token"] = tok_c
				cs["status"] = ("POWERED SWING (1.65x)" if (c_net_conn and bool(c_pw.get("powered", false))) else ("OVERLOAD SWING" if (c_net_conn and bool(c_pw.get("overloaded", false))) else ("COUNTERWEIGHT CREEP · CALM WIND" if c_calm_creep else ("HAND CRANK (FALLBACK)" if c_net_conn else ("SWINGING" if tok_c else "HAND CRANK (NO FUEL)")))))
			else:
				cs["status"] = "IDLE"
		else:
			var tid := str(cs.get("target_eid", ""))
			if tid.is_empty() or not endpoints.has(tid):
				tid = best_target
				cs["target_eid"] = tid
			if not tid.is_empty() and endpoints.has(tid):
				var tp: Vector3 = endpoints[tid]["pos"]
				var want_ang := atan2(tp.x - cpos.x, tp.z - cpos.z)
				var is_pw_c := true if (c_net_conn and c_net_running) else (false if (c_net_conn and (bool(c_pw.get("manual_override", false)) or c_calm_creep)) else bool(cs.get("powered_token", false)))
				var cap_m := (1.65 * float(c_pw.get("speed_mult", 1.0))) if (c_net_conn and bool(c_pw.get("powered", false))) else (float(c_pw.get("speed_mult", 1.0)) if (c_net_conn and c_net_running) else (0.55 if c_calm_creep else (1.0 if is_pw_c else HAND_CRANK_SPEED_MULT)))
				if not is_pw_c and not c_net_conn:
					_last_hand_crank_cranes += 1
				cs["angle"] = lerp_angle(float(cs.get("angle", 0.0)), want_ang, minf(1.0, dt * 4.0 * staff_m * cap_m * crane_spd_m))
				var next_sp := float(cs.get("swing_progress", 0.0)) + (dt * staff_m * dmg_m * rain_m * cap_m * crane_spd_m) / CRANE_CYCLE_SECONDS
				if next_sp >= 1.0:
					var tep: Dictionary = endpoints[tid]
					var tr := str(tep.get("role", ""))
					if tr == "depot":
						if _deposit_at_depot(sl, tep, save, clock):
							if raining and not shelter_m.is_empty():
								rain_transfer_events.append({"method": shelter_m, "mat": sl, "label": str(cep.get("label", "Crane"))})
							cs["suspended_load"] = ""
							cs["swing_progress"] = 0.0
							cs["powered_token"] = false
							cs["status"] = "DELIVERED"
						else:
							cs["swing_progress"] = 1.0
							cs["status"] = "RACK FULL"
							held_count += 1
					elif tr == "site":
						var res := _deliver_to_site_or_pad(sl, tid, tep, save, clock, builder)
						if bool(res.get("ok", false)):
							if raining and not shelter_m.is_empty():
								rain_transfer_events.append({"method": shelter_m, "mat": sl, "label": str(cep.get("label", "Crane"))})
							cs["suspended_load"] = ""
							cs["swing_progress"] = 0.0
							cs["powered_token"] = false
							cs["status"] = "DELIVERED"
						else:
							cs["swing_progress"] = 1.0
							cs["status"] = "PAD FULL · HOOK HELD"
							held_count += 1
					elif tr == "relay":
						var tbuf: Array = node_buffers.get(tid, [])
						if tbuf.size() < NODE_BUFFER_CAP:
							tbuf.append(sl)
							node_buffers[tid] = tbuf
							cs["suspended_load"] = ""
							cs["swing_progress"] = 0.0
							cs["powered_token"] = false
							cs["status"] = "DELIVERED"
						else:
							cs["swing_progress"] = 1.0
							cs["status"] = "BUFFER FULL · HOOK HELD"
							held_count += 1
				else:
					cs["swing_progress"] = next_sp
					if c_net_conn and bool(c_pw.get("manual_override", false)):
						cs["status"] = "HAND CRANK (FALLBACK)"
					elif c_net_conn and bool(c_pw.get("overloaded", false)):
						cs["status"] = "OVERLOAD SWING"
					elif not is_pw_c:
						cs["status"] = "HAND CRANK (NO FUEL)"
					elif raining and shelter_m.is_empty():
						_last_exposed_rain_cranes += 1
						cs["status"] = "SWINGING (WET 68%)"
					else:
						cs["status"] = "SWINGING"
			else:
				cs["status"] = "HOLDING · NO TARGET"
				held_count += 1
	return held_count

func _sync_crane_and_pad_visuals() -> void:
	for cid in _crane_visuals:
		var cv: Dictionary = _crane_visuals[cid]
		var cs: Dictionary = crane_states.get(cid, {})
		var sl := str(cs.get("suspended_load", ""))
		var st := str(cs.get("status", "IDLE"))
		var arm: Node3D = cv["arm"]
		if arm != null and is_instance_valid(arm):
			arm.rotation.y = float(cs.get("angle", 0.0))
		var sling: MeshInstance3D = cv["sling"]
		var cr: MeshInstance3D = cv["crate"]
		var lbl: Label3D = cv["label"]
		var has_load := not sl.is_empty()
		if sling != null and is_instance_valid(sling):
			sling.visible = has_load
		if cr != null and is_instance_valid(cr):
			cr.visible = has_load
		if lbl != null and is_instance_valid(lbl):
			lbl.visible = st.begins_with("QUIETED") or (has_load and (st.begins_with("PAD FULL") or st.begins_with("HOLDING") or st.begins_with("HAND CRANK")))
			if lbl.visible:
				lbl.text = st if st.begins_with("QUIETED") else ("%s: %s" % [st, sl.capitalize()] if st.begins_with("HAND CRANK") else "HOOK HELD: %s\n%s" % [sl.capitalize(), st])
	for seid in _pad_visuals:
		var arr: Array = _pad_visuals[seid]
		var buf_n := (node_buffers.get(seid, []) as Array).size()
		for i in arr.size():
			var mi: MeshInstance3D = arr[i]
			if mi != null and is_instance_valid(mi):
				mi.visible = (i < buf_n)

func step(dt: float, clock: float, save, preview_from_id := "", preview_to_pos := Vector3.ZERO, speed_mult := 1.0, stationed_map := {}, bay_builder = null, rain_intensity := 0.0, quieted_eids := {}, power_net = null) -> Dictionary:
	_bay_save = save
	var builder = bay_builder if bay_builder != null else _bay_builder
	rain_transfer_events.clear()
	var raining := rain_intensity > 0.25
	var active_count := 0
	var idle_count := 0
	var buffer_full_count := 0
	var starved_count := 0
	var damaged_links := 0
	var exposed_rain_links := 0
	var hand_crank_links := 0
	var first_idle_msg := ""

	# 0. Public Tide-Catch Rack renewable wash-up cycle (deterministic & capped at TIDE_RACK_CAP = 6)
	if save != null:
		var tide_loops := 0
		var tide_changed := false
		while clock >= float(save.tide_next_clock) and tide_loops < 8:
			save.tide_next_clock = float(save.tide_next_clock) + FirstLightBay.TIDE_CYCLE_S
			tide_loops += 1
			for wash_mat in ["driftwood", "driftwood", "scrap"]:
				if save.tide_rack_stock.size() < FirstLightBay.TIDE_RACK_CAP:
					save.tide_rack_stock.append(wash_mat)
					tide_changed = true
		if tide_changed and _bay_node != null and _bay_node.has_method("sync_tide_rack_visuals"):
			_bay_node.sync_tide_rack_visuals(save.tide_rack_stock)

	var connected_sources := {}
	for l in links:
		if bool(l.get("active", false)):
			for k in ["from_id", "to_id"]:
				var eid := str(l[k])
				if str(endpoints.get(eid, {}).get("role", "")) == "source":
					connected_sources[eid] = true
	# Sources within direct slewing crane reach of a crane that services a nearby site/depot/funicular also feed the crane!
	for cid in crane_states:
		if not endpoints.has(cid):
			continue
		var cep_st: Dictionary = endpoints[cid]
		var ckid_st := str(cep_st.get("kit_id", ""))
		var reach_st := _crane_reach_for(ckid_st)
		var dy_st := 6.5 if ckid_st == "heavy_gantry_crane" else 5.5
		var cpos: Vector3 = cep_st["pos"]
		var has_dst := false
		for tid in endpoints:
			if tid == cid: continue
			var tep_st: Dictionary = endpoints[tid]
			var tr := str(tep_st.get("role", ""))
			var is_gf_st := (ckid_st == "heavy_gantry_crane" and str(tep_st.get("kit_id", "")) == "funicular_station")
			if tr == "site" or (tr == "depot" and not _has_active_outgoing_depot_link(cid)) or is_gf_st:
				var tpos_c: Vector3 = tep_st["pos"]
				if absf(tpos_c.y - cpos.y) <= dy_st and Vector2(tpos_c.x - cpos.x, tpos_c.z - cpos.z).length() <= reach_st:
					has_dst = true
					break
		if has_dst:
			for sid in endpoints:
				if str(endpoints[sid].get("role", "")) == "source":
					var spos_c: Vector3 = endpoints[sid]["pos"]
					if absf(spos_c.y - cpos.y) <= dy_st and Vector2(spos_c.x - cpos.x, spos_c.z - cpos.z).length() <= reach_st:
						connected_sources[sid] = true

	# 1. Connected Sources extract 1 real finite unit at a time into local buffers (ZERO duplicate yield!)
	for sid in connected_sources:
		var buf: Array = node_buffers.get(sid, [])
		if buf.size() >= NODE_BUFFER_CAP:
			continue
		var src_boost := maxf(0.25, speed_mult)
		# If a worker is visibly stationed on an adjacent endpoint linked to this source, extraction cadence speeds up too!
		for l in links:
			if bool(l.get("active", false)):
				if str(l["from_id"]) == sid and stationed_map.has(str(l["to_id"])):
					src_boost = maxf(src_boost, 1.0 + float(stationed_map[str(l["to_id"])]))
				elif str(l["to_id"]) == sid and stationed_map.has(str(l["from_id"])):
					src_boost = maxf(src_boost, 1.0 + float(stationed_map[str(l["from_id"])]))
		var cad := MAST_PAD_CADENCE_S if bool(endpoints.get(sid, {}).get("is_mast_pad", false)) else SOURCE_CADENCE_S
		var t_s := float(source_timers.get(sid, cad)) + dt * src_boost
		if t_s >= cad:
			var pulled := consume_one_source_unit(sid, save)
			if not pulled.is_empty():
				t_s = fmod(t_s, cad)
				buf.append(pulled)
				produced_total += 1
				node_buffers[sid] = buf
				if str(sid).begins_with("remote:"):
					remote_deposit_dirty = true
			else:
				t_s = cad
		source_timers[sid] = t_s

	# 1b. MA-3 Industrial Stations with active, running, unblocked outgoing links feed finished items off their 6-slot output rack!
	if save != null and save.industry_stations is Dictionary:
		for l_st in links:
			if not bool(l_st.get("active", false)) or not str(l_st.get("carrying", "")).is_empty():
				continue
			var up_sid := str(l_st["from_id"] if bool(l_st.get("flow_forward", true)) else l_st["to_id"])
			var dn_sid := str(l_st["to_id"] if bool(l_st.get("flow_forward", true)) else l_st["from_id"])
			if quieted_eids.has(up_sid) or quieted_eids.has(dn_sid):
				continue
			var up_sep: Dictionary = endpoints.get(up_sid, {})
			if not BayIndustry.is_station_kit(str(up_sep.get("kit_id", ""))):
				continue
			var st_pid := str(up_sep.get("piece_id", ""))
			if not (save.industry_stations as Dictionary).has(st_pid):
				continue
			var dn_sep: Dictionary = endpoints.get(dn_sid, {})
			# Gate against JAMMED / UNPOWERED links and full downstream buffers so halted lines NEVER silently vacuum visible rack crates!
			var link_halted_pw := false
			if power_net != null:
				for ep_pchk in [up_sep, dn_sep]:
					var chk_pid := str((ep_pchk as Dictionary).get("piece_id", ""))
					if chk_pid.is_empty():
						continue
					var pq_c: Dictionary = power_net.query_machine_power(chk_pid)
					if bool(pq_c.get("connected", false)):
						var ok_c := (bool(pq_c.get("powered", false)) or bool(pq_c.get("overloaded", false)) or bool(pq_c.get("manual_override", false))) and not bool(pq_c.get("jammed", false))
						if not ok_c:
							link_halted_pw = true
							break
			if link_halted_pw:
				continue
			var dn_role_s := str(dn_sep.get("role", ""))
			var dn_sbuf: Array = node_buffers.get(dn_sid, [])
			var dn_scap := int(dn_sep.get("pad_cap", NODE_BUFFER_CAP))
			if dn_role_s != "depot" and dn_sbuf.size() >= dn_scap:
				continue
			var st_rec: Dictionary = save.industry_stations[st_pid]
			var rack: Array = st_rec.get("output_rack", []) as Array
			if rack.is_empty():
				continue
			var up_sbuf: Array = node_buffers.get(up_sid, [])
			if up_sbuf.size() >= NODE_BUFFER_CAP:
				continue
			var dn_is_st := BayIndustry.is_station_kit(str(dn_sep.get("kit_id", "")))
			var dn_ins: Dictionary = (_station_recipe_spec(dn_sid).get("inputs", {}) as Dictionary) if dn_is_st else {}
			# Do not double-queue if up_sbuf already holds an outgoing item ready for this link!
			var up_ins_s: Dictionary = _station_recipe_spec(up_sid).get("inputs", {}) as Dictionary
			var already_queued := false
			for qb in up_sbuf:
				var qbs := str(qb)
				if not up_ins_s.has(qbs) and (not dn_is_st or dn_ins.has(qbs)):
					already_queued = true
					break
			if already_queued:
				continue
			var pick_ri := -1
			for ri in rack.size():
				var cand_it := str(rack[ri])
				if not dn_is_st or dn_ins.has(cand_it):
					pick_ri = ri
					break
			if pick_ri >= 0:
				var out_it := str(rack[pick_ri])
				rack.remove_at(pick_ri)
				up_sbuf.append(out_it)
				node_buffers[up_sid] = up_sbuf
				produced_total += 1

	# 2. Each active cableway pulls 1 discrete crate upstream & delivers downstream (distance-aware + per-station staffing!)
	hauling_link_ids.clear()
	for l in links:
		var lid := str(l["id"])
		var is_active := bool(l.get("active", false))
		var hauling_now := false
		var moving_now := false
		if is_active:
			active_count += 1
			var up_id := str(l["from_id"] if bool(l.get("flow_forward", true)) else l["to_id"])
			var dn_id := str(l["to_id"] if bool(l.get("flow_forward", true)) else l["from_id"])
			var up_ep: Dictionary = endpoints.get(up_id, {})
			var dn_ep: Dictionary = endpoints.get(dn_id, {})
			var up_buf: Array = node_buffers.get(up_id, [])
			var dn_buf: Array = node_buffers.get(dn_id, [])
			var dn_role := str(dn_ep.get("role", ""))
			var dn_is_depot := (dn_role == "depot")
			var dn_is_site := (dn_role == "site")
			var dn_cap := int(dn_ep.get("pad_cap", NODE_BUFFER_CAP))
			var carry := str(l.get("carrying", ""))

			var dn_can_accept := dn_is_depot or dn_buf.size() < dn_cap
			if dn_is_site and not dn_can_accept and not up_buf.is_empty() and builder != null:
				var peek_mat := str(up_buf[0])
				var rec_s: Dictionary = builder.find_piece(str(dn_ep.get("piece_id", "")))
				if not rec_s.is_empty() and builder.site_accepts_resource(rec_s, peek_mat):
					dn_can_accept = true

			var link_is_powered := _link_is_powered(l)
			# Query live MA-2 mechanical power network on either consumer endpoint (strict worst-case precedence: JAMMED > UNPOWERED > MANUAL > OVERLOAD > POWERED)
			var net_pw_conn := false
			var net_pw_mode := ""
			var net_pw_spd := 1.0
			var net_pw_status := ""
			if power_net != null:
				var pw_prio := 0
				for ep_chk in [up_ep, dn_ep]:
					var epid := str((ep_chk as Dictionary).get("piece_id", ""))
					if epid.is_empty():
						continue
					var pq: Dictionary = power_net.query_machine_power(epid)
					if not bool(pq.get("connected", false)):
						continue
					net_pw_conn = true
					var p_mode := "unpowered"
					var p_rank := 4
					var p_spd := 0.0
					var p_st := str(pq.get("status", "NO POWER"))
					if bool(pq.get("jammed", false)):
						p_mode = "jammed"
						p_rank = 5
						p_st = "JAMMED · OVERLOAD"
					elif bool(pq.get("manual_override", false)):
						p_mode = "manual"
						p_rank = 3
						p_spd = HAND_CRANK_SPEED_MULT
						p_st = "HAND CRANK (FALLBACK)"
					elif bool(pq.get("overloaded", false)):
						p_mode = "overload"
						p_rank = 2
						p_spd = float(pq.get("speed_mult", 0.42))
						p_st = "OVERLOAD (42%)"
					elif bool(pq.get("powered", false)):
						p_mode = "powered"
						p_rank = 1
						p_spd = float(pq.get("speed_mult", 1.0))
						p_st = "HAULING"
					if p_rank > pw_prio:
						pw_prio = p_rank
						net_pw_mode = p_mode
						net_pw_spd = p_spd
						net_pw_status = p_st
					elif p_rank == pw_prio and p_mode == "powered":
						net_pw_spd = maxf(net_pw_spd, p_spd)
			if quieted_eids.has(up_id) or quieted_eids.has(dn_id):
				l["status"] = "QUIETED · 2 MISSED SHIFTS"
				hauling_now = not carry.is_empty()
			elif net_pw_conn and net_pw_mode == "jammed":
				# Safe stop on mechanical overload jam — NEVER drops in-transit cargo!
				l["status"] = "JAMMED · OVERLOAD"
				hauling_now = not carry.is_empty()
			elif net_pw_conn and net_pw_mode == "unpowered":
				# Safe stop when connected mechanical power network loses fuel/water/wind — preserves loaded cargo!
				l["status"] = net_pw_status if not net_pw_status.is_empty() else "NO POWER"
				hauling_now = not carry.is_empty()
			elif carry.is_empty():
				var up_pick_idx := -1
				if not up_buf.is_empty() and dn_can_accept:
					var up_is_st := BayIndustry.is_station_kit(str(up_ep.get("kit_id", "")))
					var up_ins: Dictionary = (_station_recipe_spec(up_id).get("inputs", {}) as Dictionary) if up_is_st else {}
					var dn_is_st2 := BayIndustry.is_station_kit(str(dn_ep.get("kit_id", "")))
					var dn_ins2: Dictionary = (_station_recipe_spec(dn_id).get("inputs", {}) as Dictionary) if dn_is_st2 else {}
					for bi in up_buf.size():
						var cand_b := str(up_buf[bi])
						if up_is_st and up_ins.has(cand_b):
							continue  # Keep raw inputs for this station's hopper instead of bypassing!
						if dn_is_st2 and not dn_ins2.has(cand_b):
							continue
						up_pick_idx = bi
						break
				if up_pick_idx >= 0 and dn_can_accept:
					carry = str(up_buf[up_pick_idx])
					up_buf.remove_at(up_pick_idx)
					l["carrying"] = carry
					l["haul_res"] = carry
					l["progress"] = 0.0
					var got_tok := false if net_pw_conn else (_consume_capstan_token(save) if link_is_powered else false)
					l["powered_token"] = got_tok
					hauling_now = true
					moving_now = true
					if net_pw_conn:
						l["status"] = net_pw_status
					elif link_is_powered and not got_tok:
						hand_crank_links += 1
						l["status"] = "HAND CRANK (NO FUEL)"
					else:
						l["status"] = "HAULING"
				elif not dn_is_depot and dn_buf.size() >= dn_cap:
					l["status"] = "PAD FULL" if dn_is_site else "BUFFER FULL"
					buffer_full_count += 1
				elif bool(l.get("heavy", false)) and not str(l.get("carrying_2", "")).is_empty():
					l["status"] = "HAULING"
				else:
					l["status"] = "STARVED"
					starved_count += 1
			else:
				hauling_now = true
				var up_hp: float = float(up_ep.get("hp_ratio", 1.0))
				var dn_hp: float = float(dn_ep.get("hp_ratio", 1.0))
				var is_dmg_slow: bool = (up_hp < 0.5 or dn_hp < 0.5)
				var dmg_mult: float = 0.5 if is_dmg_slow else 1.0
				var has_pw_tok := bool(l.get("powered_token", false))
				var powered_boost := 1.0
				if net_pw_conn:
					if net_pw_mode == "powered":
						powered_boost = maxf(0.60, net_pw_spd * 1.20)
					elif net_pw_mode == "overload":
						powered_boost = maxf(0.35, net_pw_spd)
					elif net_pw_mode == "manual":
						powered_boost = HAND_CRANK_SPEED_MULT
				elif link_is_powered:
					if has_pw_tok:
						powered_boost = 1.35
					else:
						powered_boost = HAND_CRANK_SPEED_MULT
						hand_crank_links += 1
				if is_dmg_slow:
					damaged_links += 1
					l["status"] = "DAMAGED (50%)"
				elif net_pw_conn and net_pw_mode in ["manual", "overload"]:
					l["status"] = net_pw_status
				elif not net_pw_conn and link_is_powered and not has_pw_tok:
					l["status"] = "HAND CRANK (NO FUEL)"
				else:
					l["status"] = "HAULING"
				var staff_bonus := maxf(float(stationed_map.get(up_id, 0.0)), float(stationed_map.get(dn_id, 0.0)))
				var up_sh := _endpoint_shelter_method(up_id, builder, save)
				var dn_sh := _endpoint_shelter_method(dn_id, builder, save)
				var link_shelter := "cliff_lift" if (up_sh == "cliff_lift" or dn_sh == "cliff_lift") else (dn_sh if not dn_sh.is_empty() else up_sh)
				if link_shelter == "cliff_lift" and save != null and ("cliff_cargo_lift" in save.unlocked_blueprints):
					powered_boost *= 1.25
				var rain_link_m := 1.0
				if raining and link_shelter.is_empty():
					rain_link_m = RAIN_EXPOSED_SPEED_MULT
					exposed_rain_links += 1
					if not is_dmg_slow:
						l["status"] = "WET (68%)"
				var is_heavy_l := bool(l.get("heavy", false))
				var heavy_boost := BayFreight.HEAVY_LINK_SPEED_MULT if is_heavy_l else 1.0
				var eff_mult := maxf(0.25, speed_mult) * (1.0 + staff_bonus) * powered_boost * dmg_mult * rain_link_m * heavy_boost
				var span_s := span_seconds(l)
				var next_p := float(l.get("progress", 0.0)) + (dt * eff_mult) / span_s
				if next_p >= 1.0:
					if dn_is_depot:
						if _deposit_at_depot(carry, dn_ep, save, clock):
							BayEngineering.on_real_logistics_delivery(save, l, builder)
							BayFreight.mark_link_commissioned(save, lid)
							if raining and not link_shelter.is_empty():
								rain_transfer_events.append({"method": link_shelter, "mat": carry, "label": str(dn_ep.get("label", "Depot"))})
							l["carrying"] = ""
							l["progress"] = 0.0
							l["powered_token"] = false
							moving_now = true
						else:
							l["progress"] = 1.0
							l["status"] = "RACK FULL"
							buffer_full_count += 1
					elif dn_is_site:
						var s_res := _deliver_to_site_or_pad(carry, dn_id, dn_ep, save, clock, builder)
						if bool(s_res.get("ok", false)):
							BayEngineering.on_real_logistics_delivery(save, l, builder)
							BayFreight.mark_link_commissioned(save, lid)
							if raining and not link_shelter.is_empty():
								rain_transfer_events.append({"method": link_shelter, "mat": carry, "label": str(dn_ep.get("label", "Site"))})
							l["carrying"] = ""
							l["progress"] = 0.0
							l["powered_token"] = false
							moving_now = true
						else:
							l["progress"] = 0.99
							l["status"] = "PAD FULL"
							buffer_full_count += 1
					elif dn_buf.size() < dn_cap:
						dn_buf.append(carry)
						node_buffers[dn_id] = dn_buf
						BayEngineering.on_real_logistics_delivery(save, l, builder)
						BayFreight.mark_link_commissioned(save, lid)
						if raining and not link_shelter.is_empty():
							rain_transfer_events.append({"method": link_shelter, "mat": carry, "label": str(dn_ep.get("label", "Relay"))})
						l["carrying"] = ""
						l["progress"] = 0.0
						l["powered_token"] = false
						moving_now = true
					else:
						l["progress"] = 0.99
						l["status"] = "BUFFER FULL"
						buffer_full_count += 1
				else:
					l["progress"] = next_p
					moving_now = true
			# Heavy Reinforced Cableway: 2nd staggered trolley runs independently (full rain/dry-hook/power/fallback parity!)
			if bool(l.get("heavy", false)) and not quieted_eids.has(up_id) and not quieted_eids.has(dn_id) and not (net_pw_conn and net_pw_mode in ["jammed", "unpowered"]):
				var carry2 := str(l.get("carrying_2", ""))
				if carry2.is_empty() and not str(l.get("carrying", "")).is_empty() and float(l.get("progress", 0.0)) >= 0.45 and not up_buf.is_empty() and dn_can_accept:
					var up_is_st_h := BayIndustry.is_station_kit(str(up_ep.get("kit_id", "")))
					var up_ins_h: Dictionary = (_station_recipe_spec(up_id).get("inputs", {}) as Dictionary) if up_is_st_h else {}
					var dn_is_st_h := BayIndustry.is_station_kit(str(dn_ep.get("kit_id", "")))
					var dn_ins_h: Dictionary = (_station_recipe_spec(dn_id).get("inputs", {}) as Dictionary) if dn_is_st_h else {}
					for bi2 in up_buf.size():
						var cb2 := str(up_buf[bi2])
						if up_is_st_h and up_ins_h.has(cb2):
							continue
						if dn_is_st_h and not dn_ins_h.has(cb2):
							continue
						carry2 = cb2
						up_buf.remove_at(bi2)
						l["carrying_2"] = carry2
						l["progress_2"] = 0.0
						l["powered_token_2"] = false if net_pw_conn else (_consume_capstan_token(save) if link_is_powered else false)
						moving_now = true
						break
				elif not carry2.is_empty():
					var up_hp2: float = float(up_ep.get("hp_ratio", 1.0))
					var dn_hp2: float = float(dn_ep.get("hp_ratio", 1.0))
					var is_dmg2: bool = (up_hp2 < 0.5 or dn_hp2 < 0.5)
					var dmg2: float = 0.5 if is_dmg2 else 1.0
					var has_tok2 := bool(l.get("powered_token_2", false))
					var pw2 := 1.0
					if net_pw_conn:
						pw2 = maxf(0.60, net_pw_spd * 1.20) if net_pw_mode == "powered" else (maxf(0.35, net_pw_spd) if net_pw_mode == "overload" else HAND_CRANK_SPEED_MULT)
					elif link_is_powered:
						if has_tok2:
							pw2 = 1.35
						else:
							pw2 = HAND_CRANK_SPEED_MULT
							if not hauling_now:
								hand_crank_links += 1
					var up_sh2 := _endpoint_shelter_method(up_id, builder)
					var dn_sh2 := _endpoint_shelter_method(dn_id, builder)
					var link_sh2 := "cliff_lift" if (up_sh2 == "cliff_lift" or dn_sh2 == "cliff_lift") else (dn_sh2 if not dn_sh2.is_empty() else up_sh2)
					var rain2_m := 1.0
					if raining and link_sh2.is_empty():
						rain2_m = RAIN_EXPOSED_SPEED_MULT
						if not hauling_now:
							exposed_rain_links += 1
					if not hauling_now:
						if is_dmg2:
							damaged_links += 1
							l["status"] = "DAMAGED (50%)"
						elif net_pw_conn and net_pw_mode in ["manual", "overload"]:
							l["status"] = net_pw_status
						elif not net_pw_conn and link_is_powered and not has_tok2:
							l["status"] = "HAND CRANK (NO FUEL)"
						elif raining and link_sh2.is_empty():
							l["status"] = "WET (68%)"
						else:
							l["status"] = "HAULING"
					var staff2 := maxf(float(stationed_map.get(up_id, 0.0)), float(stationed_map.get(dn_id, 0.0)))
					var eff2 := maxf(0.25, speed_mult) * (1.0 + staff2) * pw2 * dmg2 * rain2_m * BayFreight.HEAVY_LINK_SPEED_MULT
					var np2 := float(l.get("progress_2", 0.0)) + (dt * eff2) / span_seconds(l)
					if np2 >= 1.0:
						if dn_is_depot:
							if _deposit_at_depot(carry2, dn_ep, save, clock):
								BayEngineering.on_real_logistics_delivery(save, l, builder)
								BayFreight.mark_link_commissioned(save, lid)
								if raining and not link_sh2.is_empty():
									rain_transfer_events.append({"method": link_sh2, "mat": carry2, "label": str(dn_ep.get("label", "Depot"))})
								l["carrying_2"] = ""
								l["progress_2"] = 0.0
								l["powered_token_2"] = false
								moving_now = true
							else:
								l["progress_2"] = 1.0
								l["status"] = "RACK FULL"
								buffer_full_count += 1
						elif dn_is_site:
							var sr2 := _deliver_to_site_or_pad(carry2, dn_id, dn_ep, save, clock, builder)
							if bool(sr2.get("ok", false)):
								BayEngineering.on_real_logistics_delivery(save, l, builder)
								BayFreight.mark_link_commissioned(save, lid)
								if raining and not link_sh2.is_empty():
									rain_transfer_events.append({"method": link_sh2, "mat": carry2, "label": str(dn_ep.get("label", "Site"))})
								l["carrying_2"] = ""
								l["progress_2"] = 0.0
								l["powered_token_2"] = false
								moving_now = true
							else:
								l["progress_2"] = 0.99
								if not hauling_now:
									l["status"] = "PAD FULL"
									buffer_full_count += 1
						elif dn_buf.size() < dn_cap:
							dn_buf.append(carry2)
							node_buffers[dn_id] = dn_buf
							BayEngineering.on_real_logistics_delivery(save, l, builder)
							BayFreight.mark_link_commissioned(save, lid)
							if raining and not link_sh2.is_empty():
								rain_transfer_events.append({"method": link_sh2, "mat": carry2, "label": str(dn_ep.get("label", "Relay"))})
							l["carrying_2"] = ""
							l["progress_2"] = 0.0
							l["powered_token_2"] = false
							moving_now = true
						else:
							l["progress_2"] = 0.99
							if not hauling_now:
								l["status"] = "BUFFER FULL"
								buffer_full_count += 1
					else:
						l["progress_2"] = np2
						moving_now = true
			if moving_now:
				hauling_link_ids[lid] = true
		else:
			l["status"] = "IDLE"
			idle_count += 1
			if first_idle_msg.is_empty():
				first_idle_msg = str(l.get("idle_reason", "Idle line"))

		if _link_nodes.has(lid):
			var vn: Dictionary = _link_nodes[lid]
			var v_rt: Node3D = vn.get("root") as Node3D
			if v_rt != null and is_instance_valid(v_rt) and not v_rt.visible:
				continue
			var p0: Vector3 = vn["p0"]
			var p1: Vector3 = vn["p1"]
			var sag: float = vn["sag"]
			var segs: Array = vn["segs"]
			var is_hvy_v := bool(vn.get("heavy", false))
			var sway_step := int(clock * 6.0)
			var need_rope_xform := moving_now or hauling_now or int(vn.get("last_sway_step", -9999)) != sway_step
			if need_rope_xform:
				vn["last_sway_step"] = sway_step
				for i in segs.size():
					var t0 := float(i) / float(ROPE_SEGMENTS)
					var t1 := float(i + 1) / float(ROPE_SEGMENTS)
					_place_span(segs[i], _curve_point(p0, p1, sag, t0, clock), _curve_point(p0, p1, sag, t1, clock))
					if is_hvy_v and (segs[i] as MeshInstance3D).visible:
						var hs := (segs[i] as MeshInstance3D).scale
						(segs[i] as MeshInstance3D).scale = Vector3(HEAVY_ROPE_SCALE, hs.y, HEAVY_ROPE_SCALE)
			for p in vn["pulleys"]:
				var pm: MeshInstance3D = p
				pm.look_at(p1 if p == vn["pulleys"][0] else p0, Vector3.UP)
				if moving_now:
					pm.rotate_object_local(Vector3.RIGHT, clock * (4.6 if is_hvy_v else 3.4))
			var is_dmg_link: bool = (str(l.get("status", "")) == "DAMAGED (50%)")
			var is_quiet_link: bool = str(l.get("status", "")).begins_with("QUIETED")
			var lcol_mat := _active_lamp_mat if (is_active and not is_dmg_link and not is_quiet_link) else _idle_lamp_mat
			for lm in vn["lanterns"]:
				var lmm: MeshInstance3D = lm
				lmm.material_override = lcol_mat
			var forward := bool(l.get("flow_forward", true))
			var crate: Node3D = vn["crate"]
			crate.visible = hauling_now
			if hauling_now:
				var u := float(l["progress"])
				_pose_trolley(crate, vn, u if forward else 1.0 - u, clock, 0.0)
			var crate2 := vn.get("crate_2") as Node3D
			if crate2 != null:
				crate2.visible = not str(l.get("carrying_2", "")).is_empty()
				if crate2.visible:
					var u := float(l.get("progress_2", 0.0))
					_pose_trolley(crate2, vn, u if forward else 1.0 - u, clock, 1.2)

	# 3. Slewing Wharf Cranes swing crates from adjacent sources/relays onto staged site pads / depots!
	var held_cranes := _step_cranes(dt, clock, save, stationed_map, builder, rain_intensity, quieted_eids, power_net)
	exposed_rain_links += _last_exposed_rain_cranes
	hand_crank_links += _last_hand_crank_cranes
	_sync_crane_and_pad_visuals()
	_sync_stockpile_visuals(save)

	# 4. Live cable preview rope with real distance-proportional catenary sag & validity tint
	var prev_info := preview_span_info(preview_from_id, preview_to_pos)
	var show_prev := not prev_info.is_empty()
	var prev_sag := float(prev_info.get("sag", 0.7))
	var prev_mat := _preview_mat if bool(prev_info.get("valid", true)) else _preview_bad_mat
	var prev_end_pt: Vector3 = prev_info.get("to_anchor", preview_to_pos)
	for i in ROPE_SEGMENTS:
		if i < _preview_segs.size():
			var seg: MeshInstance3D = _preview_segs[i]
			if show_prev:
				seg.material_override = prev_mat
				var a0: Vector3 = endpoints[preview_from_id]["anchor"]
				var t0 := float(i) / float(ROPE_SEGMENTS)
				var t1 := float(i + 1) / float(ROPE_SEGMENTS)
				_place_span(seg, _curve_point(a0, prev_end_pt, prev_sag, t0, clock), _curve_point(a0, prev_end_pt, prev_sag, t1, clock))
			else:
				seg.visible = false

	var live_sources := 0
	for sid in connected_sources:
		if source_remaining_units(str(sid), save) > 0:
			live_sources += 1
	# Also count active multi-modal feeders (funicular terminals & producing industrial stations) on live outgoing links!
	var counted_feeders: Dictionary = {}
	for l_f in links:
		if not bool((l_f as Dictionary).get("active", false)):
			continue
		var up_f := str(l_f["from_id"]) if bool(l_f.get("flow_forward", true)) else str(l_f["to_id"])
		if counted_feeders.has(up_f) or connected_sources.has(up_f):
			continue
		var fep: Dictionary = endpoints.get(up_f, {})
		var fkid := str(fep.get("kit_id", ""))
		if fkid == "funicular_station" and save != null and not BayFreight.incline_for_piece(str(fep.get("piece_id", "")), save).is_empty():
			counted_feeders[up_f] = true
			live_sources += 1
		elif BayIndustry.is_station_kit(fkid) and not (node_buffers.get(up_f, []) as Array).is_empty():
			counted_feeders[up_f] = true
			live_sources += 1
	var rate_pm := roundi(float(live_sources) * (60.0 / SOURCE_CADENCE_S) * maxf(0.25, speed_mult))
	var pad_full_cranes := 0
	var no_target_cranes := 0
	var quieted_cnt := 0
	for cid in crane_states:
		var st_c := str((crane_states[cid] as Dictionary).get("status", ""))
		if st_c.begins_with("PAD FULL"):
			pad_full_cranes += 1
		elif st_c.begins_with("HOLDING"):
			no_target_cranes += 1
		elif st_c.begins_with("QUIETED"):
			quieted_cnt += 1
	for l_q in links:
		if str((l_q as Dictionary).get("status", "")).begins_with("QUIETED"):
			quieted_cnt += 1
	var warn_parts: Array[String] = []
	if quieted_cnt > 0:
		warn_parts.append("QUIETED (%d machine/line paused · 2 missed shifts — serve next shift to reopen)" % quieted_cnt)
	if idle_count > 0:
		warn_parts.append("IDLE LINE (%d): %s" % [idle_count, first_idle_msg])
	if pad_full_cranes > 0:
		warn_parts.append("HOOK HELD (%d crane waiting — delivery pad full! Clear pad [F])" % pad_full_cranes)
	if no_target_cranes > 0:
		warn_parts.append("HOOK HELD (%d crane holding load — retrieve at crane [F])" % no_target_cranes)
	if damaged_links > 0:
		warn_parts.append("DAMAGED (50%%) · %d damaged line(s) — repair!" % damaged_links)
	if exposed_rain_links > 0:
		warn_parts.append("WET LINE (%d exposed in rain · 68%% speed — cover pier or use cliff lift)" % exposed_rain_links)
	if hand_crank_links > 0:
		warn_parts.append("HAND CRANK (%d powered line/crane out of fuel · 45%% speed — barter fuel [T] or haul from Kiln Fuel Hulk)" % hand_crank_links)
	var warn := " · ".join(warn_parts)
	return {
		"total": links.size(),
		"active": active_count,
		"idle": idle_count,
		"damaged": damaged_links,
		"exposed_rain": exposed_rain_links,
		"hand_crank": hand_crank_links,
		"fuel_drums": int(save.fuel_drums) if save != null else 0,
		"capstan_charges": int(save.capstan_charges) if save != null else 0,
		"rain_events": rain_transfer_events.duplicate(true),
		"buffer_full": buffer_full_count,
		"cranes_held": held_cranes,
		"suspended_loads": suspended_crane_count(),
		"starved": starved_count,
		"throughput_per_min": rate_pm,
		"delivered_total": delivered_total,
		"produced_total": produced_total,
		"deposited_manual_total": deposited_manual_total,
		"discarded_total": discarded_total,
		"buffered_total": total_buffered_and_in_transit(),
		"last_delivery": last_delivery_text,
		"preview": prev_info,
		"warning": warn,
	}

func _deposit_at_depot(res_id: String, depot_ep: Dictionary, save, clock: float) -> bool:
	if save == null:
		return false
	if res_id == "fuel_drums":
		save.fuel_drums = mini(999, int(save.fuel_drums) + 1)
		delivered_total += 1
		delivered_counts["fuel_drums"] = int(delivered_counts.get("fuel_drums", 0)) + 1
		last_delivery_text = "+1 Fuel Drum -> %s" % str(depot_ep.get("label", "Depot"))
		last_delivery_clock = clock
		return true
	if res_id == "fish_baskets":
		save.fish_baskets = mini(BayIndustry.FISH_BASKET_CAP, int(save.fish_baskets) + 1)
		delivered_total += 1
		delivered_counts["fish_baskets"] = int(delivered_counts.get("fish_baskets", 0)) + 1
		last_delivery_text = "+1 Fish Basket -> %s" % str(depot_ep.get("label", "Depot"))
		last_delivery_clock = clock
		return true
	var rname := res_id if save.resources.has(res_id) else "driftwood"
	var dep_site := BayEngineering.site_at_pos(depot_ep.get("pos", Vector3.ZERO) as Vector3) if depot_ep.has("pos") else ""
	# Sprint 08 · Outpost/yard cableways feeding First Light Airship Mooring Mast load directly into moored Sovereign Dawn's onboard Sky-Workshop stores!
	if dep_site.is_empty() and str(depot_ep.get("kit_id", "")) == "airship_mast" and _sky_harbour != null and _sky_harbour.dock_state == "docked" and _sky_harbour.active_berth_id(save) == "first_light":
		BaySkyHarbour.receive_onboard_supply(rname, 1, save)
		delivered_total += 1
		delivered_counts[rname] = int(delivered_counts.get(rname, 0)) + 1
		last_delivery_text = "+1 %s -> Sovereign Dawn Sky-Workshop" % rname.capitalize().replace("_", " ")
		last_delivery_clock = clock
		return true
	if BayEngineering.is_frontier_site_id(dep_site):
		var dep_rk := BayEngineering.deposit_crate_to_rack(save, dep_site, rname, 1)
		if not bool(dep_rk.get("ok", false)):
			return false
		delivered_total += 1
		delivered_counts[rname] = int(delivered_counts.get(rname, 0)) + 1
		last_delivery_text = "+1 %s -> %s Rack" % [rname.capitalize().replace("_", " "), str(BayEngineering.site_by_id(dep_site).get("short", dep_site))]
		last_delivery_clock = clock
		return true
	save.resources[rname] = mini(99999, int(save.resources[rname]) + 1)
	delivered_total += 1
	delivered_counts[rname] = int(delivered_counts.get(rname, 0)) + 1
	last_delivery_text = "+1 %s -> %s" % [rname.capitalize().replace("_", " "), str(depot_ep.get("label", "Depot"))]
	last_delivery_clock = clock
	return true

## FM-2: Hides/restores distant Frontier cableway ropes, trolleys & bollards in sync with ProcgenFrontier.active_chunks!
func sync_frontier_visual_visibility(frontier_node) -> Dictionary:
	var total_fl := 0
	var vis_fl := 0
	for lid in _link_nodes:
		var vn: Dictionary = _link_nodes[lid] as Dictionary
		var p0: Vector3 = vn.get("p0", Vector3.ZERO)
		var p1: Vector3 = vn.get("p1", Vector3.ZERO)
		var mid := (p0 + p1) * 0.5
		if Vector2(mid.x, mid.z).length() < 4000.0:
			continue
		total_fl += 1
		var ckey: Vector2i = ProcgenFrontier.chunk_coord(mid)
		var want_vis: bool = frontier_node != null and (frontier_node.active_chunks is Dictionary) and bool((frontier_node.active_chunks as Dictionary).has(ckey))
		var rt: Node3D = vn.get("root") as Node3D
		if rt != null and is_instance_valid(rt):
			rt.visible = want_vis
		if want_vis:
			vis_fl += 1
	if _bollard_root != null and is_instance_valid(_bollard_root):
		for bc in _bollard_root.get_children():
			if bc is Node3D:
				var bp: Vector3 = (bc as Node3D).position
				if Vector2(bp.x, bp.z).length() >= 4000.0:
					var bkey: Vector2i = ProcgenFrontier.chunk_coord(bp)
					(bc as Node3D).visible = frontier_node != null and (frontier_node.active_chunks is Dictionary) and bool((frontier_node.active_chunks as Dictionary).has(bkey))
	if _crane_fx_root != null and is_instance_valid(_crane_fx_root):
		for cc in _crane_fx_root.get_children():
			if cc is Node3D:
				var cp_fx: Vector3 = (cc as Node3D).position
				if Vector2(cp_fx.x, cp_fx.z).length() >= 4000.0:
					var ckey_fx: Vector2i = ProcgenFrontier.chunk_coord(cp_fx)
					(cc as Node3D).visible = frontier_node != null and (frontier_node.active_chunks is Dictionary) and bool((frontier_node.active_chunks as Dictionary).has(ckey_fx))
	return {"frontier_links": total_fl, "visible_frontier_links": vis_fl}

func hud_summary() -> Dictionary:
	var active_c := 0
	var idle_c := 0
	var first_idle := ""
	var src_c := 0
	for l in links:
		if bool(l.get("active", false)):
			active_c += 1
			for k in ["from_id", "to_id"]:
				if str(endpoints.get(str(l[k]), {}).get("role", "")) == "source":
					src_c += 1
		else:
			idle_c += 1
			if first_idle.is_empty():
				first_idle = str(l.get("idle_reason", "Idle line"))
	var q_cnt := 0
	for cid in crane_states:
		if str((crane_states[cid] as Dictionary).get("status", "")).begins_with("QUIETED"):
			q_cnt += 1
	for l in links:
		if str((l as Dictionary).get("status", "")).begins_with("QUIETED"):
			q_cnt += 1
	var w_parts: Array[String] = []
	if q_cnt > 0:
		w_parts.append("QUIETED (%d machine/line paused · 2 missed shifts — serve next shift to reopen)" % q_cnt)
	if idle_c > 0:
		w_parts.append("IDLE LINE (%d): %s" % [idle_c, first_idle])
	return {
		"total": links.size(),
		"active": active_c,
		"idle": idle_c,
		"throughput_per_min": roundi(float(maxi(src_c, 1 if active_c > 0 else 0)) * (60.0 / SOURCE_CADENCE_S)),
		"delivered_total": delivered_total,
		"produced_total": produced_total,
		"buffered_total": total_buffered_and_in_transit(),
		"last_delivery": last_delivery_text,
		"warning": " · ".join(w_parts),
	}
