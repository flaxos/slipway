extends Node3D
## Sprint P5 · Visiting Seaplanes, Tier 1-2 Harbour Upgrades, Trade-Only Scrip & Resident Crew.
## Guarantees: ZERO scrip is awarded outside explicit visitor trade contracts.

const WorldSign = preload("res://game/rendering/world_sign.gd")
const Palette = preload("res://game/palette.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const BayOutposts = preload("res://game/bay/bay_outposts.gd")
const BaySkyHarbour = preload("res://game/bay/bay_sky_harbour.gd")
const FrontierContent = preload("res://game/frontier/frontier_content.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")
const LanternmouthController = preload("res://game/lanternmouth/lanternmouth_controller.gd")
const PilotWalk = preload("res://game/pilot_walk.gd")
const BayFleet = preload("res://game/bay/bay_fleet.gd")
const BayNavGraph = preload("res://game/bay/bay_nav_graph.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const Contact = preload("res://game/shore_contact.gd")

const AVIATOR_GLB_PATH := "res://game/assets/aviator/aviator.glb"
static var _aviator_tmpl: PackedScene = null
static var _aviator_checked := false

const VISITOR_DOCK_POS := FirstLightBay.CENTER + Vector3(-16.5, 0.85, -4.0)
const WHARF_HOME_ANCHOR := FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 20.0)
const FISH_SELLER_POS := FirstLightBay.CENTER + Vector3(11.5, 0.12, 48.2)
const FISH_STEPS_POS := FirstLightBay.CENTER + Vector3(11.5, FirstLightBay.BEACH_Y, 56.8)
const VISITOR_BOARD_REACH_M := 8.5
const SHIFT_SECONDS := 360.0
const SUPPER_WINDOW_S := 40.0
const MORNING_WALK_S := 20.0
const FISH_BASKET_SCRIP := 6
const FISH_BASKET_WOOD := 2
const MEALS_PER_BASKET := 4
const FISH_SELLER_RESTOCK_S := 75.0

const COMMUTER_POOL := [
	{"id": "commuter_nora", "name": "Nora", "role": "Reef Commuter · Rigging & Galley", "job": "rigging"},
	{"id": "commuter_bram", "name": "Bram", "role": "Reef Commuter · Wharf Shipwright", "job": "mechanic"},
]

const TRADES := [
	{"id": "sell_planks", "key": KEY_1, "label": "Sell 2 Milled Planks", "inputs": {"planks": 2}, "scrip": 22},
	{"id": "sell_rope_brass", "key": KEY_2, "label": "Sell 1 Rope + 1 Brass Fitting", "inputs": {"rope": 1, "fittings": 1}, "scrip": 28},
	{"id": "sell_wreck_brass", "key": KEY_3, "label": "Sell 2 Salvaged Scrap + 1 Brass", "inputs": {"scrap": 2, "brass": 1}, "scrip": 24},
]

const BLUEPRINTS := [
	{
		"id": "bp_tier2_social",
		"key": KEY_4,
		"label": "Blueprint Pack: Lantern Tavern & Crew Bunkhouse",
		"cost_scrip": 15,
		"unlocks": ["tavern_hall", "crew_bunkhouse"],
	},
]

const RECRUIT_POOL := [
	{"id": "crew_maren", "name": "Maren", "role": "Rigging & Crane Hand", "job": "rigging", "cost_scrip": 20, "bonus": "+45% stationed haul & crane speed"},
	{"id": "crew_tomas", "name": "Tomas", "role": "Harbour Shipwright", "job": "mechanic", "cost_scrip": 20, "bonus": "Tends Wharf, assembles sites & repairs gear"},
	{"id": "crew_kip", "name": "Kip", "role": "Lookout Watcher", "job": "gunner", "cost_scrip": 20, "bonus": "Early pirate scout warning & turret fire"},
]

const CREW_JOBS := ["rigging", "salvage", "mechanic", "gunner"]
const CREW_JOB_LABELS := {
	"rigging": "Rigging & Crane (+45% at station)",
	"salvage": "Beach Salvage (finite piles / Tide Rack)",
	"mechanic": "Shipwright (+8 HP repair / assemble)",
	"gunner": "Turret & Lookout (+35% DPS, +12s bell)",
}

const VISITORS := [
	{"name": "Capt. Mara", "origin": "Kiln Bay Ferry Co.", "hull_color": Color("#d96a3b"), "demand_id": "sell_wreck_brass", "demand_bonus": 6},
	{"name": "Nils", "origin": "Bellwater Timber Guild", "hull_color": Color("#4a8278"), "demand_id": "sell_planks", "demand_bonus": 6},
	{"name": "Sora", "origin": "Wren's Grotto Salvage", "hull_color": Color("#c89646"), "demand_id": "sell_rope_brass", "demand_bonus": 6},
]

const VISITOR_HOLD_TRADES := 4  ## Trades a visiting captain buys before hold is full & they cast off

var visitor_state := "idle"   ## "idle" | "approaching" | "docked" | "departing"
var visitor_idx := 0
var visitor_progress := 0.0
var visitor_timer := 0.0
var visitor_trades_done := 0
var visitor_dock_target := VISITOR_DOCK_POS
var visitor_pos := VISITOR_DOCK_POS
var visitor_yaw := 0.0

var tier_just_promoted := ""
var last_job_msg := ""
var last_radio_speaker := ""
var last_radio_line := ""
var last_shift_summary := ""
var last_shift_visitor_meals := 0
var society_visuals_dirty := false
var site_just_assembled := false
var nav_graph: RefCounted = null
var _salvage_toggle := 0
var _last_nav_sig := ""

var fish_seller_state := "away"  ## "away" | "approaching" | "docked" | "departing"
var fish_seller_progress := 0.0
var fish_seller_pos := FISH_SELLER_POS + Vector3(45.0, 0.0, -55.0)
var _fish_skiff_root: Node3D
var _fish_skiff_body: StaticBody3D
var _fish_skiff_label: Label3D
var _cached_bed_survey: Dictionary = {"total_beds": 0, "accessible_beds": 0, "blocked_beds": 0, "blocked_names": [], "bunk_positions": []}
var _bed_cache_nav_rev := -1
var _bed_cache_topo_rev := -1
var _step_flying_map: Dictionary = {}
var _step_maint_map: Dictionary = {}
var _step_sky_pax_map: Dictionary = {}
var _step_sky_op_map: Dictionary = {}
var _in_step := false

var _plane_root: Node3D
var _plane_props: Array[Node3D] = []
var _hull_mat: StandardMaterial3D
var _livery_slots: Array[Dictionary] = []
var _crew_root: Node3D
var _crew_nodes: Array[Dictionary] = []
var _npr = null
var _status_msg := ""

func setup(npr_pipeline) -> void:
	_npr = npr_pipeline
	nav_graph = BayNavGraph.new()
	_build_visitor_plane()
	_build_fish_seller_skiff()
	_crew_root = Node3D.new()
	_crew_root.name = "HarbourResidents"
	add_child(_crew_root)

func _build_fish_seller_skiff() -> void:
	_fish_skiff_root = Node3D.new()
	_fish_skiff_root.name = "VisitingFishSellerSkiff"
	_fish_skiff_root.visible = false
	add_child(_fish_skiff_root)
	var sk_glb := KitVisuals.build_hero_prop("fish_seller_skiff")
	if sk_glb != null:
		sk_glb.name = "FishSellerSkiffGLB"
		_fish_skiff_root.add_child(sk_glb)
	else:
		var h := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.0, 0.7, 3.8)
		h.mesh = bm
		h.material_override = _std(Color("#2d6964"), 0.72)
		h.position = Vector3(0.0, 0.35, 0.0)
		_fish_skiff_root.add_child(h)
	_fish_skiff_label = WorldSign.new()
	_fish_skiff_label.text = "REEF FISH SKIFF [F]\n2 Baskets (6 scrip / 2 Wood)"
	_fish_skiff_label.font_size = 32
	_fish_skiff_label.pixel_size = 0.0072
	_fish_skiff_label.modulate = Color("#c8f4df")
	_fish_skiff_label.position = Vector3(0.0, 2.85, 0.0)
	_fish_skiff_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_fish_skiff_root.add_child(_fish_skiff_label)
	var fsh := BoxShape3D.new()
	fsh.size = Vector3(2.15, 1.4, 5.95)
	_fish_skiff_body = Contact.solid(_fish_skiff_root, fsh, Vector3(0.0, 0.45, -0.18), 0)
	if _npr != null:
		_npr.convert_subtree(_fish_skiff_root)

func _nav_signature(bay_builder, save = null) -> String:
	var n_extra := FirstLightBay.extra_surfaces.size()
	var parts: PackedStringArray = [str(bay_builder.placed.size() if bay_builder != null else 0), str(n_extra)]
	if bay_builder != null:
		for p in bay_builder.placed:
			parts.append("%s:%s" % [str(p.get("id", "")), str(p.get("state", "complete"))])
	if save != null:
		if save.get("skycar_lines") is Array:
			for ln_raw in save.skycar_lines:
				if ln_raw is Dictionary:
					var ln: Dictionary = ln_raw
					parts.append("sc:%s:%s:%s" % [str(ln.get("id", "")), "1" if bool(ln.get("commissioned", false)) else "0", "1" if bool(ln.get("service_open", false)) else "0"])
		if save.get("freight_routes") is Dictionary:
			for inc_raw in ((save.freight_routes as Dictionary).get("inclines", []) as Array):
				if inc_raw is Dictionary:
					var inc: Dictionary = inc_raw
					parts.append("inc:%s:%s" % [str(inc.get("id", "")), "1" if bool(inc.get("commissioned", false)) else "0"])
	return ",".join(parts)

func rebuild_nav_graph(bay_node, bay_builder, save = null) -> void:
	if nav_graph == null:
		nav_graph = BayNavGraph.new()
	nav_graph.rebuild(bay_node, bay_builder, save)
	_last_nav_sig = _nav_signature(bay_builder, save)
	for cn in _crew_nodes:
		if str(cn.get("state", "")) != "RIDING_SKYCAR":
			cn["path"] = []
			cn["path_idx"] = 0
		# Immediately drop station status if the stationed piece was cut off from the wharf!
		var spid := str(cn.get("station_piece_id", ""))
		if not spid.is_empty() and bay_builder != null:
			var rec: Dictionary = bay_builder.find_piece(spid)
			if rec.is_empty() or not nav_graph.is_reachable(WHARF_HOME_ANCHOR, rec["pos"] as Vector3):
				cn["stationed"] = false
				cn["station_piece_id"] = ""

func _std(col: Color, rough := 0.72, metal := 0.08) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _build_visitor_plane() -> void:
	_plane_root = Node3D.new()
	_plane_root.name = "VisitingTraderPlane"
	_plane_root.visible = false
	add_child(_plane_root)
	_plane_props.clear()
	_livery_slots.clear()
	_hull_mat = _std(Color("#d96a3b"), 0.50)

	var loaded := BayFleet.load_craft_model("moth", _plane_props)
	if loaded != null and loaded.get_child_count() > 0:
		loaded.name = "VisitorMothGLB"
		_plane_root.add_child(loaded)
		_bind_livery_slots(loaded, "CourierSage", _hull_mat)
		if _npr != null:
			_npr.convert_subtree(_plane_root)
		for slot in _livery_slots:
			var mi: MeshInstance3D = slot["mi"]
			var si: int = int(slot["surface"])
			var cur := mi.get_surface_override_material(si)
			if cur != null:
				mi.set_surface_override_material(si, cur.duplicate())
		return

	# Procedural fallback if moth.glb is absent
	var wing_mat := _std(Palette.SAIL, 0.65)
	var float_mat := _std(Color("#6b4932"), 0.8)
	var brass_mat := _std(Palette.BRASS_BRIGHT, 0.3, 0.7)
	var glass_mat := _std(Color("#366078"), 0.25)

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.5, 1.35, 6.4)
	body.mesh = bm
	body.material_override = _hull_mat
	body.position = Vector3(0, 1.0, 0)
	_plane_root.add_child(body)
	_livery_slots.append({"mi": body, "surface": -1})

	var wing := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(9.4, 0.22, 1.75)
	wing.mesh = wm
	wing.material_override = wing_mat
	wing.position = Vector3(0, 1.78, -0.5)
	_plane_root.add_child(wing)

	var tail := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(3.1, 0.16, 0.95)
	tail.mesh = tm
	tail.material_override = _hull_mat
	tail.position = Vector3(0, 1.38, 2.85)
	_plane_root.add_child(tail)
	_livery_slots.append({"mi": tail, "surface": -1})

	var fin := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.18, 1.25, 1.1)
	fin.mesh = fm
	fin.material_override = _hull_mat
	fin.position = Vector3(0, 1.95, 2.8)
	_plane_root.add_child(fin)
	_livery_slots.append({"mi": fin, "surface": -1})

	var canopy := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.15, 0.65, 1.45)
	canopy.mesh = cm
	canopy.material_override = glass_mat
	canopy.position = Vector3(0, 1.72, -1.0)
	_plane_root.add_child(canopy)

	for sx in [-1.25, 1.25]:
		var flt := MeshInstance3D.new()
		var flm := BoxMesh.new()
		flm.size = Vector3(0.55, 0.45, 4.3)
		flt.mesh = flm
		flt.material_override = float_mat
		flt.position = Vector3(sx, -0.18, -0.2)
		_plane_root.add_child(flt)
		var strut := MeshInstance3D.new()
		var stm := CylinderMesh.new()
		stm.top_radius = 0.05
		stm.bottom_radius = 0.05
		stm.height = 1.25
		strut.mesh = stm
		strut.material_override = brass_mat
		strut.position = Vector3(sx * 0.72, 0.42, -0.2)
		_plane_root.add_child(strut)

	var spinner := Node3D.new()
	spinner.position = Vector3(0, 1.05, -3.32)
	_plane_root.add_child(spinner)
	for bi in 2:
		var blade := MeshInstance3D.new()
		var blm := BoxMesh.new()
		blm.size = Vector3(2.15, 0.16, 0.05) if bi == 0 else Vector3(0.16, 2.15, 0.05)
		blade.mesh = blm
		blade.material_override = brass_mat
		spinner.add_child(blade)
	_plane_props = [spinner]
	if _npr != null:
		_npr.convert_subtree(_plane_root)

func _bind_livery_slots(node: Node, target_mat_name: String, mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(si)
				if sm != null and sm.resource_name == target_mat_name:
					mi.set_surface_override_material(si, mat)
					_livery_slots.append({"mi": mi, "surface": si})
	for c in node.get_children():
		_bind_livery_slots(c, target_mat_name, mat)

func _apply_visitor_livery(col: Color) -> void:
	if _hull_mat != null:
		_hull_mat.albedo_color = col
	for slot in _livery_slots:
		var mi: MeshInstance3D = slot["mi"]
		if mi == null or not is_instance_valid(mi):
			continue
		var si: int = int(slot["surface"])
		var m: Material = mi.material_override if si < 0 else mi.get_surface_override_material(si)
		if m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter("albedo_color", col)
		elif m is StandardMaterial3D:
			(m as StandardMaterial3D).albedo_color = col

static func _is_inner_piece(rec: Dictionary) -> bool:
	var p: Vector3 = rec.get("pos", Vector3.ZERO) as Vector3
	return Vector2(p.x, p.z).length() < 4000.0

static func _count_inner_with_tag(bay_builder, tag: String) -> int:
	if bay_builder == null:
		return 0
	var c := 0
	for rec in bay_builder.pieces_with_tag(tag):
		if _is_inner_piece(rec):
			c += 1
	return c

static func _inner_completed_count(bay_builder) -> int:
	if bay_builder == null:
		return 0
	var c := 0
	for rec in bay_builder.placed:
		if str(rec.get("state", "complete")) == "complete" and _is_inner_piece(rec):
			c += 1
	return c

## Returns {resident_id: true} for every resident currently posted to claimed Frontier Islands.
static func active_pioneer_crew_ids(save) -> Dictionary:
	var out: Dictionary = {}
	if save == null or not (save.frontier_state is Dictionary):
		return out
	for raw_pid in ((save.frontier_state as Dictionary).get("pioneer_crew", []) as Array):
		var s := str(raw_pid)
		if not s.is_empty():
			out[s] = true
	return out

func bed_survey(bay_builder) -> Dictionary:
	var total_beds := 0
	var acc_beds := 0
	var blocked_beds := 0
	var blocked_names: Array[String] = []
	var bunk_positions: Array[Dictionary] = []
	if bay_builder == null:
		return {"total_beds": 0, "accessible_beds": 0, "blocked_beds": 0, "blocked_names": blocked_names, "bunk_positions": bunk_positions}
	var use_nav: bool = nav_graph != null and not (nav_graph.nodes as Array).is_empty()
	for rec in bay_builder.placed:
		if str(rec.get("state", "complete")) != "complete":
			continue
		if not _is_inner_piece(rec):
			continue
		var kid := str(rec.get("kit_id", ""))
		var beds := 0
		if kid == "crew_bunkhouse":
			beds = 2
		elif kid in ["fuel_pump_dock", "watch_lantern_shack", "tavern_hall"]:
			beds = 1
		if beds <= 0:
			continue
		total_beds += beds
		var p: Vector3 = rec["pos"]
		var ok := true
		if use_nav:
			ok = nav_graph.is_reachable(WHARF_HOME_ANCHOR, p)
		var lbl := _piece_display_name(rec)
		if ok:
			acc_beds += beds
		else:
			blocked_beds += beds
			if not (lbl in blocked_names):
				blocked_names.append(lbl)
		bunk_positions.append({
			"piece_id": str(rec["id"]),
			"kit_id": kid,
			"pos": p,
			"name": lbl,
			"beds": beds,
			"accessible": ok,
		})
	return {
		"total_beds": total_beds,
		"accessible_beds": acc_beds,
		"blocked_beds": blocked_beds,
		"blocked_names": blocked_names,
		"bunk_positions": bunk_positions,
	}

func max_berths(bay_builder) -> int:
	var cur_nav_rev: int = int(nav_graph.revision) if nav_graph != null else -1
	var cur_topo_rev: int = int(bay_builder.topology_revision) if (bay_builder != null and bay_builder.get("topology_revision") != null) else -1
	if _bed_cache_nav_rev >= 0 and cur_nav_rev == _bed_cache_nav_rev and cur_topo_rev == _bed_cache_topo_rev:
		return int(_cached_bed_survey.get("accessible_beds", 0))
	return int(bed_survey(bay_builder)["accessible_beds"])

func has_reachable_tavern(bay_builder) -> bool:
	if bay_builder == null:
		return false
	var use_nav: bool = nav_graph != null and not (nav_graph.nodes as Array).is_empty()
	for rec in bay_builder.pieces_with_tag("tavern"):
		if not _is_inner_piece(rec):
			continue
		if not use_nav or nav_graph.is_reachable(WHARF_HOME_ANCHOR, rec["pos"] as Vector3):
			return true
	return false

func nearest_reachable_tavern(from_pos: Vector3, bay_builder) -> Dictionary:
	var q := _nearest_reachable_piece(from_pos, bay_builder, ["tavern"])
	return q.get("rec", {}) as Dictionary

func is_supper_window(clock: float, save) -> bool:
	if save == null:
		return false
	var rem := float(save.shift_next_clock) - clock
	return rem > 0.0 and rem <= SUPPER_WINDOW_S

func is_morning_commute_window(clock: float, save) -> bool:
	if save == null or int(save.shift_index) <= 0:
		return false
	var elapsed := clock - (float(save.shift_next_clock) - SHIFT_SECONDS)
	return elapsed >= 0.0 and elapsed <= MORNING_WALK_S

func resident_ids_unique(save) -> bool:
	if save == null:
		return true
	var seen_r: Dictionary = {}
	for r in save.residents:
		var rid := str((r as Dictionary).get("id", ""))
		if rid.is_empty() or seen_r.has(rid):
			return false
		seen_r[rid] = true
	var seen_h: Dictionary = {}
	for hh in save.settled_households:
		var hid := str((hh as Dictionary).get("id", ""))
		if hid.is_empty() or seen_h.has(hid) or not seen_r.has(hid):
			return false
		seen_h[hid] = true
	var seen_n: Dictionary = {}
	for cn in _crew_nodes:
		var nid := str((cn as Dictionary).get("id", ""))
		if nid.is_empty() or seen_n.has(nid):
			return false
		seen_n[nid] = true
	if not (save.pending_commuter as Dictionary).is_empty():
		var pcid := str((save.pending_commuter as Dictionary).get("id", ""))
		if seen_r.has(pcid) or seen_h.has(pcid):
			return false
	# Sprint MA-5: Zero cloning across Skycar cabins & operators!
	if save.get("skycar_lines") is Array:
		var seen_pax: Dictionary = {}
		var seen_ops: Dictionary = {}
		for l_raw in save.skycar_lines:
			if not (l_raw is Dictionary):
				continue
			var ln: Dictionary = l_raw
			var opid := str(ln.get("operator_id", ""))
			if not opid.is_empty():
				if not seen_r.has(opid) or seen_ops.has(opid):
					return false
				seen_ops[opid] = true
			for c_raw in (ln.get("cabins", []) as Array):
				if not (c_raw is Dictionary):
					continue
				for pid_raw in ((c_raw as Dictionary).get("passengers", []) as Array):
					var px := str(pid_raw)
					if px.is_empty() or not seen_r.has(px) or seen_pax.has(px):
						return false
					seen_pax[px] = true
		for op_k in seen_ops:
			if seen_pax.has(op_k):
				return false
	return true

func has_resident_id(save, rid: String) -> bool:
	if save == null:
		return false
	for r in save.residents:
		if str((r as Dictionary).get("id", "")) == rid:
			return true
	return false

func _next_commuter_candidate(save, exclude_id := "") -> Dictionary:
	if save == null:
		return {}
	for cand in COMMUTER_POOL:
		var cid := str(cand["id"])
		if cid == exclude_id:
			continue
		if not has_resident_id(save, cid):
			return cand.duplicate()
	return {}

func near_fish_seller(foot_pos: Vector3) -> bool:
	if fish_seller_state != "docked":
		return false
	if absf(foot_pos.y - FirstLightBay.BEACH_Y) > 2.6:
		return false
	var d_steps := Vector2(foot_pos.x - FISH_STEPS_POS.x, foot_pos.z - FISH_STEPS_POS.z).length()
	var d_skiff := Vector2(foot_pos.x - FISH_SELLER_POS.x, foot_pos.z - FISH_SELLER_POS.z).length()
	return d_steps <= 7.2 or d_skiff <= 7.5

func buy_fish_basket(save, use_barter := false, clock := -1.0) -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	if fish_seller_state != "docked" or int(save.fish_seller_stock) <= 0:
		var wait_s := maxi(1, ceili(maxf(0.0, float(save.fish_seller_next_clock) - maxf(0.0, clock))))
		return {"ok": false, "reason": "Reef fish skiff away — next catch in ~%ds" % wait_s}
	if int(save.fish_baskets) >= 64:
		return {"ok": false, "reason": "Fish larder full (64/64 baskets)"}
	if use_barter:
		if int(save.resources.get("driftwood", 0)) < FISH_BASKET_WOOD:
			return {"ok": false, "reason": "Need %d Driftwood to barter for a Fish Basket" % FISH_BASKET_WOOD}
		save.resources["driftwood"] = int(save.resources["driftwood"]) - FISH_BASKET_WOOD
	else:
		if int(save.scrip) < FISH_BASKET_SCRIP:
			return {"ok": false, "reason": "Need %d scrip (or barter %d Driftwood [0])" % [FISH_BASKET_SCRIP, FISH_BASKET_WOOD]}
		save.scrip -= FISH_BASKET_SCRIP
	save.fish_seller_stock = maxi(0, int(save.fish_seller_stock) - 1)
	save.fish_baskets = mini(64, int(save.fish_baskets) + 1)
	var extra := ""
	if int(save.fish_seller_stock) == 0:
		fish_seller_state = "departing"
		fish_seller_progress = 0.0
		var clk_now := clock if clock >= 0.0 else float(save.clock)
		save.fish_seller_next_clock = clk_now + FISH_SELLER_RESTOCK_S
		extra = " Sold out — reef skiff heading back for fresh catch."
	var pay_lbl := "%d Driftwood" % FISH_BASKET_WOOD if use_barter else "%d scrip" % FISH_BASKET_SCRIP
	return {
		"ok": true,
		"msg": "Bought 1 Fish Basket for %s (Stock: %d baskets · %d left on skiff).%s" % [pay_lbl, save.fish_baskets, save.fish_seller_stock, extra],
	}

func cook_tavern_meals(save, bay_builder) -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	if not has_reachable_tavern(bay_builder):
		return {"ok": false, "reason": "Build & connect the Slipway Lantern Tavern to cook shift meals"}
	if int(save.fish_baskets) < 1:
		return {"ok": false, "reason": "No Fish Baskets — buy from Reef Fish Skiff at east fish steps [F] or [9/0]"}
	if int(save.tavern_meals) > 32 - MEALS_PER_BASKET:
		return {"ok": false, "reason": "Tavern galley full (%d/32 meals)" % save.tavern_meals}
	save.fish_baskets -= 1
	save.tavern_meals = mini(32, int(save.tavern_meals) + MEALS_PER_BASKET)
	return {
		"ok": true,
		"meals": MEALS_PER_BASKET,
		"msg": "Tavern galley cooked 1 Fish Basket -> +%d hot shift meals (%d ready)!" % [MEALS_PER_BASKET, save.tavern_meals],
	}

const FUEL_BARTER_WOOD := 2

func barter_fuel_drum(save) -> Dictionary:
	## Sprint 05 · Mara barters replacement sealed capstan fuel drums for Driftwood (prevents fuel soft-lock!).
	if save == null:
		return {"ok": false, "reason": "No save"}
	if visitor_state != "docked":
		return {"ok": false, "reason": "Wait for a trader to dock at your Fuel Dock to barter fuel drums."}
	if int(save.fuel_drums) >= 999:
		return {"ok": false, "reason": "Fuel drum rack full (999/999)"}
	if int(save.resources.get("driftwood", 0)) < FUEL_BARTER_WOOD:
		return {"ok": false, "reason": "Need %d Driftwood to barter 1 Sealed Fuel Drum with %s." % [FUEL_BARTER_WOOD, current_captain_name().get_slice(" (", 0)]}
	save.resources["driftwood"] = int(save.resources["driftwood"]) - FUEL_BARTER_WOOD
	save.fuel_drums = mini(999, int(save.fuel_drums) + 1)
	return {
		"ok": true,
		"fuel_drums": int(save.fuel_drums),
		"msg": "Bartered %d Driftwood with %s -> +1 Sealed Fuel Drum (%d drums, %d/12 capstan tokens)." % [
			FUEL_BARTER_WOOD, current_captain_name(), int(save.fuel_drums), int(save.capstan_charges),
		],
	}

func resolve_commuter_offer(choice: String, save, bay_builder, bay_node = null) -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	var pc: Dictionary = save.pending_commuter
	if pc.is_empty():
		return {"ok": false, "reason": "No commuter settlement request open right now"}
	var cid := str(pc.get("id", ""))
	var cname := str(pc.get("name", "Commuter"))
	var crole := str(pc.get("role", "Harbour Hand"))
	var cjob := str(pc.get("job", "rigging"))
	if choice == "accept":
		if int(save.missed_shifts_streak) >= 2:
			return {"ok": false, "reason": "New settlement moves paused after 2 missed shifts — serve a full shift first!"}
		if has_resident_id(save, cid):
			save.pending_commuter = {}
			return {"ok": false, "reason": "%s is already a resident" % cname}
		var b_info := bed_survey(bay_builder)
		var acc := int(b_info["accessible_beds"])
		if save.residents.size() >= acc:
			return {"ok": false, "reason": "No accessible spare bed (%d/%d) — check bunk walkways!" % [save.residents.size(), acc]}
		var bunk_pid := ""
		for bp in b_info["bunk_positions"]:
			if bool(bp["accessible"]) and str(bp["kit_id"]) == "crew_bunkhouse":
				bunk_pid = str(bp["piece_id"])
				break
		save.residents.append({
			"id": cid,
			"name": cname,
			"role": crole,
			"job": cjob,
			"settled": true,
		})
		save.settled_households.append({
			"id": cid,
			"name": cname,
			"role": crole,
			"job": cjob,
			"settled_shift": int(save.shift_index),
			"basket_due_shift": int(save.shift_index) + 2,
			"building_id": bunk_pid,
		})
		save.pending_commuter = {}
		var mem: Dictionary = save.person_memory.get(cid, {})
		mem["settled"] = true
		mem["settled_shift"] = int(save.shift_index)
		save.person_memory[cid] = mem
		sync_residents(save, bay_builder)
		if bay_node != null and bay_node.has_method("sync_society_visuals"):
			bay_node.sync_society_visuals(save, bay_builder, _npr)
		else:
			society_visuals_dirty = true
		last_radio_speaker = "nora" if cid == "commuter_nora" else "porter_bram"
		last_radio_line = "Thank you! I've hung the awning above the bunk — see you at morning shift and evening supper."
		return {"ok": true, "msg": "%s settled at First Light! Lit awning window added (+1 household basket order / 2 shifts)." % cname}
	elif choice == "defer":
		pc["status"] = "deferred"
		save.pending_commuter = pc
		var mem_d: Dictionary = save.person_memory.get(cid, {})
		mem_d["deferred_count"] = int(mem_d.get("deferred_count", 0)) + 1
		save.person_memory[cid] = mem_d
		return {"ok": true, "msg": "Deferred %s's move for now — they'll keep sailing the reef and ask again when ready." % cname}
	elif choice == "commuter_route":
		pc["status"] = "commuter_route"
		save.pending_commuter = pc
		var mem_c: Dictionary = save.person_memory.get(cid, {})
		mem_c["commuter_route"] = true
		save.person_memory[cid] = mem_c
		return {"ok": true, "msg": "Kept %s on the visiting commuter launch (no bunk claimed; you can invite them later)." % cname}
	return {"ok": false, "reason": "Unknown commuter response"}

func on_sheltered_rain_transfer(method: String, clock: float, save, bay_node, bay_builder) -> bool:
	if save == null or not method in ["covered_davit", "cliff_lift"]:
		return false
	var cur: Dictionary = save.chapters.get("dry_hook", {})
	if str(cur.get("state", "unseen")) == "complete":
		return false
	if not has_resident_id(save, "crew_maren"):
		# Record factual early rain transfer so when Maren joins she starts straight at acknowledgement!
		var hf: Dictionary = save.person_memory.get("harbour_facts", {})
		if str(hf.get("early_rain_method", "")).is_empty():
			hf["early_rain_method"] = method
			save.person_memory["harbour_facts"] = hf
		return false
	var prev_state := str(cur.get("state", "unseen"))
	var early := (prev_state == "unseen")
	save.chapters["dry_hook"] = {
		"state": "complete",
		"method": method,
		"commissioned_clock": maxf(0.0, clock),
	}
	var mem: Dictionary = save.person_memory.get("crew_maren", {})
	mem["dry_hook_done"] = true
	mem["dry_hook_method"] = method
	mem["dry_hook_early"] = early
	save.person_memory["crew_maren"] = mem
	if bay_node != null and bay_node.has_method("sync_society_visuals"):
		bay_node.sync_society_visuals(save, bay_builder, _npr)
	else:
		society_visuals_dirty = true
	last_radio_speaker = "maren"
	if early:
		last_radio_line = "You beat the squall before I even called it — dry cargo already moving! I put up a sheltered passenger stop at my old post."
	elif method == "covered_davit":
		last_radio_line = "Roofed timber over the davit kept the squall right off! I built a dry passenger stop at my old wharf post."
	else:
		last_radio_line = "That cliff hoist kept every crate dry right through the rain! I built a dry passenger stop at my old wharf post."
	last_job_msg = "Chapter complete · The dry hook (%s) — Maren's Dry Passenger Stop built on Old Wharf!" % ("Covered Pier" if method == "covered_davit" else "Cliff Hoist")
	return true

static func tier_label(tier: String) -> String:
	match tier:
		"fishing_slip": return "Tier 1 · Fishing Slip"
		"seaplane_wharf": return "Tier 2 · Seaplane Wharf"
		"trading_port": return "Tier 3 · Trading Port"
		"sky_harbour": return "Tier 5 · Sky Harbour"
		_: return "Tier 0 · Derelict Cove"

static func is_tier4_industrial_port(save, bay_builder = null) -> bool:
	if save == null or save.tier != "trading_port":
		return false
	if not (save.claimed_outposts as Array).is_empty():
		return true
	if save.industry_stations is Dictionary and not (save.industry_stations as Dictionary).is_empty():
		return true
	if bay_builder != null and bay_builder.count_with_tag("industry_station") > 0:
		return true
	return false

static func harbour_display_tier_label(save, bay_builder = null) -> String:
	if is_tier4_industrial_port(save, bay_builder):
		return "Tier 4 · Industrial Port"
	return tier_label(save.tier if save != null else "derelict_cove")

static func next_tier_checklist_text(save, bay_builder = null) -> String:
	if save == null:
		return ""
	var built_n := _inner_completed_count(bay_builder) if bay_builder != null else (save.pieces as Array).size()
	var fuel_n := _count_inner_with_tag(bay_builder, "fuel") if bay_builder != null else 0
	var social_n := (_count_inner_with_tag(bay_builder, "tavern") + _count_inner_with_tag(bay_builder, "bunkhouse")) if bay_builder != null else 0
	var hangar_n := _count_inner_with_tag(bay_builder, "hangar") if bay_builder != null else 0
	var trade_n := (_count_inner_with_tag(bay_builder, "market") + _count_inner_with_tag(bay_builder, "warehouse")) if bay_builder != null else 0
	var mast_n := _count_inner_with_tag(bay_builder, "airship_mast") if bay_builder != null else 0
	if save.tier == "derelict_cove":
		return "Milestone -> Tier 1 Fishing Slip: Build 2 harbour pieces (%d/2) incl. Workbench or Fuel Dock" % mini(2, built_n)
	if save.tier == "fishing_slip":
		return "Milestone -> Tier 2 Seaplane Wharf: Fuel Dock (%d/1) · Tavern/Bunkhouse (%d/1) · Crew (%d/1)" % [
			mini(1, fuel_n), mini(1, social_n), mini(1, (save.residents as Array).size()),
		]
	if save.tier == "seaplane_wharf":
		return "Milestone -> Tier 3 Trading Port: Twin Seaplane Hangar (%d/1) + Warehouse or Market Hall (%d/1)" % [
			mini(1, hangar_n), mini(1, trade_n),
		]
	if save.tier == "trading_port":
		if not is_tier4_industrial_port(save, bay_builder):
			return "Milestone -> Tier 4 Industrial Port: Claim 1 Outpost Beacon [F] or build 1 Powered Industry Station [B -> Tab]"
		var has_mast_bp: bool = "airship_mast" in (save.unlocked_blueprints as Array)
		return "Milestone -> Tier 5 Sky Harbour: Kiln Sky Mast Charter (%s) & build Airship Mooring Mast (%d/1)" % [
			"OWNED ✓" if has_mast_bp else "24 scrip at Kiln", mini(1, mast_n),
		]
	return "Tier 5 Sky Harbour ✓ · Hail Sovereign Dawn [K] · Spark Festival [J] -> Frontier & Lanternmouth"

static func _tier_rank(t: String) -> int:
	var idx := BaySave.TIERS.find(t)
	return maxi(0, idx)

func evaluate_tier(save, bay_builder, bay_node) -> String:
	if save == null or bay_builder == null:
		return "derelict_cove"
	var want := "derelict_cove"
	var has_infra: bool = (_count_inner_with_tag(bay_builder, "workbench") + _count_inner_with_tag(bay_builder, "fuel") + _count_inner_with_tag(bay_builder, "dock") + _count_inner_with_tag(bay_builder, "winch")) >= 1
	if _inner_completed_count(bay_builder) >= 2 and has_infra:
		want = "fishing_slip"
	if want == "fishing_slip" and _count_inner_with_tag(bay_builder, "fuel") >= 1 and (_count_inner_with_tag(bay_builder, "tavern") >= 1 or (_count_inner_with_tag(bay_builder, "bunkhouse") >= 1 and save.trade_income > 0)):
		if not save.residents.is_empty():
			want = "seaplane_wharf"
	if want == "seaplane_wharf" and _count_inner_with_tag(bay_builder, "hangar") >= 1 and (_count_inner_with_tag(bay_builder, "market") >= 1 or _count_inner_with_tag(bay_builder, "warehouse") >= 1):
		want = "trading_port"
	if want == "trading_port" and _count_inner_with_tag(bay_builder, "airship_mast") >= 1:
		want = "sky_harbour"
	if _tier_rank(save.tier) > _tier_rank(want):
		want = save.tier
	if want != save.tier:
		save.tier = want
		tier_just_promoted = want
	if bay_node != null and bay_node.has_method("set_tier_state"):
		bay_node.set_tier_state(save.tier)
	return save.tier

static func default_job_for(res_id: String) -> String:
	if res_id in ["crew_tomas", "crew_bran"]:
		return "mechanic"
	if res_id in ["crew_kip", "crew_ivo", "crew_nadia"]:
		return "gunner"
	if res_id == "crew_lin":
		return "salvage"
	return "rigging"

static func resident_job(r: Dictionary) -> String:
	var j := str(r.get("job", ""))
	if j in CREW_JOBS:
		return j
	return default_job_for(str(r.get("id", "")))

static func count_job(save, job: String) -> int:
	if save == null:
		return 0
	var c := 0
	for r in save.residents:
		if resident_job(r) == job:
			c += 1
	return c

static func active_flight_pilot_ids(save) -> Dictionary:
	## Sprint 07 · Returns {pilot_id: route_dict} for every resident actively flying a scheduled hull!
	## Guarantees single active duty: a pilot away flying cannot simultaneously run a crane or eat at the tavern.
	var out: Dictionary = {}
	if save == null:
		return out
	for r_raw in save.supply_routes:
		if not r_raw is Dictionary:
			continue
		var rd: Dictionary = r_raw
		var st := str(rd.get("stage", "outbound"))
		if st in ["paused", "relieved"]:
			continue
		var pid := str(rd.get("pilot_id", ""))
		if not pid.is_empty():
			out[pid] = rd
	# Sprint 09 · Also reserve pilot actively flying Branch A evening commuter ferry crossing!
	if save.civic_state is Dictionary and float((save.civic_state as Dictionary).get("evening_duty_left_s", 0.0)) > 0.0:
		var ev_pid := str((save.civic_state as Dictionary).get("evening_pilot_id", ""))
		if not ev_pid.is_empty() and not out.has(ev_pid):
			out[ev_pid] = {"craft_id": "evening_ferry", "hub_id": "far_lantern", "stage": "evening_crossing"}
	return out

static func active_maint_crew_ids(save) -> Dictionary:
	## Sprint 07 · Returns {crew_id: craft_id} for any ground mechanic currently running Hangar Maintenance!
	var out: Dictionary = {}
	if save == null:
		return out
	for cid in save.hull_states:
		var hs: Dictionary = save.hull_states[cid] as Dictionary
		if bool(hs.get("in_maintenance", false)):
			var mcid := str(hs.get("maint_crew_id", ""))
			if not mcid.is_empty():
				out[mcid] = str(cid)
	return out

static func active_skycar_operator_ids(save) -> Dictionary:
	## Sprint MA-5 · Returns {operator_id: line_dict} for any named resident exclusively staffing a Skycar line!
	var out: Dictionary = {}
	if save == null or not (save.get("skycar_lines") is Array):
		return out
	for l_raw in save.skycar_lines:
		if not (l_raw is Dictionary):
			continue
		var ln: Dictionary = l_raw
		var opid := str(ln.get("operator_id", ""))
		if not opid.is_empty():
			out[opid] = ln
	return out

static func active_skycar_passenger_ids(save) -> Dictionary:
	## Sprint MA-5 · Returns {resident_id: {line_id, cabin_id, line_name}} for every resident currently riding inside a Skycar cabin!
	var out: Dictionary = {}
	if save == null or not (save.get("skycar_lines") is Array):
		return out
	for l_raw in save.skycar_lines:
		if not (l_raw is Dictionary):
			continue
		var ln: Dictionary = l_raw
		for c_raw in (ln.get("cabins", []) as Array):
			if not (c_raw is Dictionary):
				continue
			var cab: Dictionary = c_raw
			for p_raw in (cab.get("passengers", []) as Array):
				var pid_s := str(p_raw)
				if not pid_s.is_empty():
					out[pid_s] = {
						"line_id": str(ln.get("id", "")),
						"cabin_id": str(cab.get("id", "")),
						"line_name": str(ln.get("name", "Skycar")),
						"cabin_state": str(cab.get("state", "docked_a")),
					}
	return out

func crew_abandon_warning(pilot_id: String, save, bay_builder) -> String:
	## Tells the player BEFORE dispatching a pilot which wharf station or task they will leave unmanned!
	if save == null or pilot_id.is_empty():
		return ""
	var r_name := pilot_id
	var r_job := ""
	var r_idx := -1
	for i in save.residents.size():
		if str((save.residents[i] as Dictionary).get("id", "")) == pilot_id:
			r_name = str((save.residents[i] as Dictionary).get("name", pilot_id))
			r_job = resident_job(save.residents[i])
			r_idx = i
			break
	if r_idx >= 0 and r_idx < _crew_nodes.size():
		var cn: Dictionary = _crew_nodes[r_idx]
		if bool(cn.get("stationed", false)) and not str(cn.get("station_piece_id", "")).is_empty() and bay_builder != null:
			var rec: Dictionary = bay_builder.find_piece(str(cn["station_piece_id"]))
			if not rec.is_empty():
				return "%s leaves %s unmanned" % [r_name, _piece_display_name(rec)]
		var cur_task := str(cn.get("task", ""))
		if not cur_task.is_empty() and cur_task != "Idle":
			return "%s leaves %s" % [r_name, cur_task]
	if not r_job.is_empty():
		return "%s leaves %s duty" % [r_name, r_job]
	return ""

func cycle_resident_job(res_idx: int, save, bay_builder) -> Dictionary:
	if save == null or res_idx < 0 or res_idx >= save.residents.size():
		return {"ok": false, "reason": "No resident in slot %d" % (res_idx + 1)}
	var r: Dictionary = save.residents[res_idx]
	var rid_c := str(r.get("id", ""))
	var flying_map := active_flight_pilot_ids(save)
	if flying_map.has(rid_c):
		var rt: Dictionary = flying_map[rid_c]
		return {"ok": false, "reason": "%s is away flying %s -> %s — relieve or wait for return before reassigning!" % [
			str(r.get("name", rid_c)), str(rt.get("craft_id", "")).capitalize(), str(rt.get("hub_id", "")).capitalize(),
		]}
	var maint_map := active_maint_crew_ids(save)
	if maint_map.has(rid_c):
		return {"ok": false, "reason": "%s is servicing %s on the Hangar Maintenance Trestle — wait for service completion before reassigning!" % [
			str(r.get("name", rid_c)), str(maint_map[rid_c]).capitalize(),
		]}
	var sky_op_map := active_skycar_operator_ids(save)
	if sky_op_map.has(rid_c):
		var ln_op: Dictionary = sky_op_map[rid_c]
		return {"ok": false, "reason": "%s is operating %s — relieve them at the Skycar Drive Station [Shift+F] before reassigning!" % [
			str(r.get("name", rid_c)), str(ln_op.get("name", "Skycar")),
		]}
	var sky_pax_map := active_skycar_passenger_ids(save)
	if sky_pax_map.has(rid_c):
		return {"ok": false, "reason": "%s is riding inside a Skycar cabin — wait until disembarked before reassigning!" % str(r.get("name", rid_c))}
	var cur := resident_job(r)
	var next_idx := (CREW_JOBS.find(cur) + 1) % CREW_JOBS.size()
	var nxt := str(CREW_JOBS[next_idx])
	r["job"] = nxt
	for hh_raw in save.settled_households:
		var hh: Dictionary = hh_raw
		if str(hh.get("id", "")) == str(r.get("id", "")):
			hh["job"] = nxt
	sync_residents(save, bay_builder)
	return {"ok": true, "job": nxt, "msg": "Assigned %s -> %s" % [str(r["name"]), str(CREW_JOB_LABELS.get(nxt, nxt))]}

func haul_speed_multiplier(save) -> float:
	if save == null:
		return 1.0
	var flying_map := active_flight_pilot_ids(save)
	var maint_map := active_maint_crew_ids(save)
	var sky_op_map := active_skycar_operator_ids(save)
	var sky_pax_map := active_skycar_passenger_ids(save)
	var active_rig := 0
	for i in save.residents.size():
		var rid_h := str((save.residents[i] as Dictionary).get("id", ""))
		if flying_map.has(rid_h) or maint_map.has(rid_h) or sky_op_map.has(rid_h) or sky_pax_map.has(rid_h):
			continue
		var job := resident_job(save.residents[i])
		if job == "rigging" and i < _crew_nodes.size():
			var cn: Dictionary = _crew_nodes[i]
			if bool(cn.get("stationed", false)) and str(cn.get("unreachable_msg", "")).is_empty():
				active_rig += 1
	return 1.0 + float(active_rig) * 0.20

## Per-station rigging boost map: {"piece:<pid>": 0.45} ONLY for stations where a worker is visibly stationed & connected!
## Short-shift workers (missing bed path or supper meal) deliver reduced +0.25 boost with clear cause shown.
func stationed_endpoints(save) -> Dictionary:
	var out: Dictionary = {}
	if save == null:
		return out
	var flying_map := active_flight_pilot_ids(save)
	var maint_map := active_maint_crew_ids(save)
	var sky_op_map := active_skycar_operator_ids(save)
	var sky_pax_map := active_skycar_passenger_ids(save)
	for i in mini(save.residents.size(), _crew_nodes.size()):
		var rid_s := str((save.residents[i] as Dictionary).get("id", ""))
		if flying_map.has(rid_s) or maint_map.has(rid_s) or sky_op_map.has(rid_s) or sky_pax_map.has(rid_s):
			continue
		if resident_job(save.residents[i]) != "rigging":
			continue
		var cn: Dictionary = _crew_nodes[i]
		if not bool(cn.get("stationed", false)) or not str(cn.get("unreachable_msg", "")).is_empty():
			continue
		var spid := str(cn.get("station_piece_id", ""))
		if not spid.is_empty():
			var short_sh := bool((save.residents[i] as Dictionary).get("short_shift", false)) or bool(cn.get("bed_blocked", false))
			out["piece:" + spid] = 0.25 if short_sh else 0.45
	return out

func crew_status_summary(res_idx: int) -> Dictionary:
	if res_idx < 0 or res_idx >= _crew_nodes.size():
		return {"state": "IDLE", "task": "", "unreachable_msg": "", "stationed": false, "station_piece_id": "", "bed_blocked": false}
	var cn: Dictionary = _crew_nodes[res_idx]
	return {
		"state": str(cn.get("state", "IDLE")),
		"task": str(cn.get("task", "")),
		"unreachable_msg": str(cn.get("unreachable_msg", "")),
		"stationed": bool(cn.get("stationed", false)),
		"station_piece_id": str(cn.get("station_piece_id", "")),
		"bed_blocked": bool(cn.get("bed_blocked", false)),
		"deliveries": int(cn.get("deliveries", 0)),
		"repairs": int(cn.get("repairs", 0)),
		"lift_rides": int(cn.get("lift_rides", 0)),
		"skycar_rides": int(cn.get("skycar_rides", 0)),
		"suppers": int(cn.get("suppers", 0)),
	}

func any_unreachable_warnings() -> Array[String]:
	var out: Array[String] = []
	for cn in _crew_nodes:
		var msg := str(cn.get("unreachable_msg", ""))
		if not msg.is_empty():
			out.append(msg)
		elif bool(cn.get("bed_blocked", false)):
			out.append("Bed path broken for %s — rebuild bunk walkway" % str(cn.get("name", "Crew")))
	return out

static func _set_owner_recursive(node: Node, owner: Node) -> void:
	for c in node.get_children():
		c.owner = owner
		_set_owner_recursive(c, owner)

static func _get_aviator_template() -> PackedScene:
	if _aviator_checked:
		return _aviator_tmpl
	_aviator_checked = true
	var abs_p := ProjectSettings.globalize_path(AVIATOR_GLB_PATH)
	if FileAccess.file_exists(abs_p):
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(AVIATOR_GLB_PATH, st) == OK:
			var gen := doc.generate_scene(st)
			if gen is Node3D:
				_set_owner_recursive(gen, gen)
				var ps := PackedScene.new()
				if ps.pack(gen) == OK:
					_aviator_tmpl = ps
				gen.free()
	return _aviator_tmpl

static func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var f := _find_anim_player(c)
		if f != null:
			return f
	return null

func _tint_resident_garments(node: Node, coat_mat: Material, scarf_mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(si)
				if sm != null:
					if sm.resource_name == "AviatorJacket":
						mi.set_surface_override_material(si, coat_mat)
					elif sm.resource_name == "AviatorScarf":
						mi.set_surface_override_material(si, scarf_mat)
	for c in node.get_children():
		_tint_resident_garments(c, coat_mat, scarf_mat)

static func _skycar_seat_fallback_pos(rid: String, save, bay_builder) -> Vector3:
	if save == null or bay_builder == null or rid.is_empty() or not (save.skycar_lines is Array):
		return FirstLightBay.FOOT_SPAWN
	const SEAT_OFFS := [
		Vector3(-0.36, 0.24, -0.30), Vector3(0.36, 0.24, -0.30),
		Vector3(-0.36, 0.24, 0.30), Vector3(0.36, 0.24, 0.30),
	]
	for l_raw in save.skycar_lines:
		if not (l_raw is Dictionary):
			continue
		var ln: Dictionary = l_raw
		var ra: Dictionary = bay_builder.find_piece(str(ln.get("station_a_pid", "")))
		var rb: Dictionary = bay_builder.find_piece(str(ln.get("station_b_pid", "")))
		if ra.is_empty() or rb.is_empty():
			continue
		var pts: Array[Vector3] = [
			(ra["pos"] as Vector3) + Basis(Vector3.UP, -float(ra.get("yaw", 0.0))) * Vector3(0.0, 4.25, -0.55)
		]
		for tpid in (ln.get("tower_pids", []) as Array):
			var tr: Dictionary = bay_builder.find_piece(str(tpid))
			if not tr.is_empty():
				pts.append((tr["pos"] as Vector3) + Vector3(0.0, 7.45, 0.0))
		pts.append((rb["pos"] as Vector3) + Basis(Vector3.UP, -float(rb.get("yaw", 0.0))) * Vector3(0.0, 4.25, -0.55))
		var total := 0.0
		for pi in range(pts.size() - 1):
			total += pts[pi].distance_to(pts[pi + 1])
		total = maxf(1.0, total)
		var dock_f := clampf(3.2 / maxf(12.0, total), 0.03, 0.18)
		var cabs: Array = ln.get("cabins", []) as Array
		for ci in cabs.size():
			var cab: Dictionary = cabs[ci]
			var pax: Array = cab.get("passengers", []) as Array
			var s_idx := pax.find(rid)
			if s_idx >= 0:
				var p_eff := lerpf(dock_f, 1.0 - dock_f, clampf(float(cab.get("progress", 0.0)), 0.0, 1.0))
				var target_d := p_eff * total
				var acc := 0.0
				var lat := 1.0 if ci == 0 else -1.0
				for si in range(pts.size() - 1):
					var a := pts[si]
					var b := pts[si + 1]
					var seg_l := maxf(0.001, a.distance_to(b))
					if acc + seg_l >= target_d or si == pts.size() - 2:
						var lt := clampf((target_d - acc) / seg_l, 0.0, 1.0)
						var sag := clampf(seg_l * 0.032, 0.35, 3.6)
						var fwd := (b - a).normalized()
						var right := fwd.cross(Vector3.UP)
						right = Vector3.RIGHT if right.length_squared() < 0.001 else right.normalized()
						var cab_root := a.lerp(b, lt) - Vector3(0.0, sin(lt * PI) * sag + 2.68, 0.0) + right * (1.45 * lat)
						return cab_root + Basis(Vector3.UP, atan2(fwd.x, fwd.z)) * SEAT_OFFS[s_idx % SEAT_OFFS.size()]
					acc += seg_l
	return FirstLightBay.FOOT_SPAWN

## FM-2: Enlists an existing free resident onto the Pioneer Crew for claimed Frontier Islands (zero cloning, strict single-duty exclusivity!).
static func assign_pioneer_resident(save, resident_id: String) -> Dictionary:
	if save == null or resident_id.is_empty():
		return {"ok": false, "reason": "No resident specified."}
	if (save.frontier_claims as Array).is_empty():
		return {"ok": false, "reason": "Claim a Frontier Island first before posting Pioneer Crew."}
	var flying := active_flight_pilot_ids(save)
	if flying.has(resident_id):
		return {"ok": false, "reason": "Resident is away flying an AI route — relieve before Frontier posting."}
	var maint := active_maint_crew_ids(save)
	if maint.has(resident_id):
		return {"ok": false, "reason": "Resident is on Hangar Maintenance duty — wait before Frontier posting."}
	var sky_ops := active_skycar_operator_ids(save)
	if sky_ops.has(resident_id):
		return {"ok": false, "reason": "Resident is operating an active Skycar line — relieve before Frontier posting."}
	var sky_pax := active_skycar_passenger_ids(save)
	if sky_pax.has(resident_id):
		return {"ok": false, "reason": "Resident is currently riding inside a Skycar cabin — wait until disembarked."}
	for r_raw in save.residents:
		if r_raw is Dictionary and str((r_raw as Dictionary).get("id", "")) == resident_id:
			if not str((r_raw as Dictionary).get("carry_res", "")).is_empty():
				return {"ok": false, "reason": "Resident is carrying salvage — let them deposit before Frontier posting."}
			break
	if not FrontierContent.add_pioneer_crew(save, resident_id):
		return {"ok": false, "reason": "Unknown resident: %s" % resident_id}
	return {"ok": true, "msg": "Posted %s to Frontier Pioneer Crew." % resident_id}

static func _pioneer_spawn_pos(rid: String, save, bay_builder, sky_op_now: Dictionary, slot_i: int) -> Vector3:
	if save == null:
		return Vector3.ZERO
	BayEngineering.sync_frontier_sites(save)
	# 1. If operating a Frontier Skycar, spawn at that Skycar's exact Frontier Island dock apron!
	if sky_op_now.has(rid) and bay_builder != null:
		var ln_op: Dictionary = sky_op_now[rid]
		var fsid := ""
		for sk_k in ["station_a_pid", "station_b_pid"]:
			var ra: Dictionary = bay_builder.find_piece(str(ln_op.get(sk_k, "")))
			if not ra.is_empty():
				var cand_fs := BayEngineering.site_at_pos(ra["pos"] as Vector3)
				if BayEngineering.is_frontier_site_id(cand_fs):
					fsid = cand_fs
					break
		if BayEngineering.is_frontier_site_id(fsid):
			var fs := BayEngineering.site_by_id(fsid)
			var ap: Vector3 = fs.get("ashore_pos", fs["dock_pos"])
			return ap + Vector3(cos(float(slot_i) * 1.4) * 1.1, 0.0, sin(float(slot_i) * 1.4) * 1.1)
	# 2. Check whether rid is listed in frontier_state.pioneer_crew
	var pcrew: Array = (save.frontier_state as Dictionary).get("pioneer_crew", []) if save.frontier_state is Dictionary else []
	if not (rid in pcrew) or (save.frontier_claims as Array).is_empty():
		return Vector3.ZERO
	# Prefer open/commissioned Frontier Skycar islands (distributing multiple commuters across active islands!), else any Frontier Skycar island, else first claim!
	if bay_builder != null and save.skycar_lines is Array:
		var open_fsites: Array[String] = []
		var any_fsites: Array[String] = []
		for l_raw in save.skycar_lines:
			if l_raw is Dictionary:
				var ld2: Dictionary = l_raw as Dictionary
				var fsid2 := ""
				for sk_k2 in ["station_a_pid", "station_b_pid"]:
					var ra2: Dictionary = bay_builder.find_piece(str(ld2.get(sk_k2, "")))
					if not ra2.is_empty():
						var c_fs2 := BayEngineering.site_at_pos(ra2["pos"] as Vector3)
						if BayEngineering.is_frontier_site_id(c_fs2):
							fsid2 = c_fs2
							break
				if not fsid2.is_empty():
					if not (fsid2 in any_fsites):
						any_fsites.append(fsid2)
					if bool(ld2.get("commissioned", false)) and bool(ld2.get("service_open", false)) and not (fsid2 in open_fsites):
						open_fsites.append(fsid2)
		var pool: Array[String] = open_fsites if not open_fsites.is_empty() else any_fsites
		if not pool.is_empty():
			var pick_fs := pool[slot_i % pool.size()]
			var fs2 := BayEngineering.site_by_id(pick_fs)
			if not fs2.is_empty():
				var ap2: Vector3 = fs2.get("ashore_pos", fs2["dock_pos"])
				return ap2 + Vector3(cos(float(slot_i) * 1.4) * 1.1, 0.0, sin(float(slot_i) * 1.4) * 1.1)
	var first_cid := str(save.frontier_claims[0])
	var fs0 := BayEngineering.site_by_id(BayEngineering.frontier_site_id(first_cid))
	if not fs0.is_empty():
		var ap0: Vector3 = fs0.get("ashore_pos", fs0["dock_pos"])
		return ap0 + Vector3(cos(float(slot_i) * 1.4) * 1.1, 0.0, sin(float(slot_i) * 1.4) * 1.1)
	return Vector3.ZERO

## FM-2: Hides/shows Frontier Pioneer resident avatars cleanly when their Frontier chunk evicts/re-enters!
func sync_pioneer_visibility(frontier_node) -> Dictionary:
	var total_p := 0
	var vis_p := 0
	for cn in _crew_nodes:
		var cp: Vector3 = cn.get("pos", Vector3.ZERO) as Vector3
		if Vector2(cp.x, cp.z).length() < 4000.0:
			cn["frontier_hidden"] = false
			continue
		total_p += 1
		var ckey: Vector2i = ProcgenFrontier.chunk_coord(cp)
		var want_vis: bool = frontier_node != null and (frontier_node.active_chunks is Dictionary) and bool((frontier_node.active_chunks as Dictionary).has(ckey))
		cn["frontier_hidden"] = not want_vis
		var rn: Node3D = cn.get("node") as Node3D
		if rn != null and is_instance_valid(rn):
			if str(cn.get("state", "")) != "FLYING_ROUTE":
				rn.visible = want_vis
		if want_vis:
			vis_p += 1
	return {"frontier_pioneers": total_p, "visible_pioneers": vis_p}

func sync_residents(save, bay_builder, skycars = null) -> void:
	if _crew_root == null:
		return
	for c in _crew_root.get_children():
		c.queue_free()
	_crew_nodes.clear()
	if save == null:
		return
	var av_tmpl := _get_aviator_template()
	var seen_sync: Dictionary = {}
	for i in save.residents.size():
		var r: Dictionary = save.residents[i]
		var rid_s := str(r.get("id", ""))
		if rid_s.is_empty() or seen_sync.has(rid_s):
			continue
		seen_sync[rid_s] = true
		var job := resident_job(r)
		var rig := Node3D.new()
		rig.name = "Resident_" + str(r["id"])
		_crew_root.add_child(rig)
		var coat_col := Color("#3b6482") if job == "rigging" else (Color("#8a4f38") if job == "mechanic" else (Color("#8f3430") if job == "gunner" else Color("#3e6d56")))
		var scarf_col := Color("#e6a64c") if i % 3 == 0 else (Color("#48a69e") if i % 3 == 1 else Color("#d95a42"))
		var anim_player: AnimationPlayer = null
		var want_clip := "Fixing_Kneeling" if job == "mechanic" else ("Idle_Loop" if job == "gunner" else "Walk_Loop")
		if av_tmpl != null:
			var inst := av_tmpl.instantiate() as Node3D
			if inst != null:
				inst.name = "ResidentAviatorGLB"
				rig.add_child(inst)
				_tint_resident_garments(inst, _std(coat_col, 0.62, 0.05), _std(scarf_col, 0.78, 0.0))
				anim_player = _find_anim_player(inst)
				if anim_player != null:
					anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
					for clip in ["Walk_Loop", "Sprint_Loop", "Carry_Walk", "Carry_Idle", "Idle_Loop", "Fixing_Kneeling"]:
						if anim_player.has_animation(clip):
							var a := anim_player.get_animation(clip)
							if a != null:
								a.loop_mode = Animation.LOOP_LINEAR
					var play_c := want_clip if anim_player.has_animation(want_clip) else "Walk_Loop"
					if anim_player.has_animation(play_c):
						anim_player.play(play_c)
						anim_player.advance(float(i) * 0.65)
		if anim_player == null and rig.get_child_count() == 0:
			var torso := MeshInstance3D.new()
			var tm := CapsuleMesh.new()
			tm.radius = 0.24
			tm.height = 0.85
			torso.mesh = tm
			torso.material_override = _std(coat_col, 0.78)
			torso.position = Vector3(0, 1.05, 0)
			rig.add_child(torso)
			var head := MeshInstance3D.new()
			var hm := SphereMesh.new()
			hm.radius = 0.19
			hm.height = 0.38
			head.mesh = hm
			head.material_override = _std(Color("#e8be96"), 0.72)
			head.position = Vector3(0, 1.62, 0)
			rig.add_child(head)
			var cap := MeshInstance3D.new()
			var cmm := CylinderMesh.new()
			cmm.top_radius = 0.21
			cmm.bottom_radius = 0.24
			cmm.height = 0.16
			cap.mesh = cmm
			cap.material_override = _std(Palette.BRASS, 0.5)
			cap.position = Vector3(0, 1.78, 0)
			rig.add_child(cap)
			for lx in [-0.11, 0.11]:
				var leg := MeshInstance3D.new()
				var lm := CylinderMesh.new()
				lm.top_radius = 0.08
				lm.bottom_radius = 0.08
				lm.height = 0.75
				leg.mesh = lm
				leg.material_override = _std(Color("#2d3238"), 0.86)
				leg.position = Vector3(lx, 0.38, 0)
				rig.add_child(leg)
		# Physical carried crate & mechanic repair spark indicator
		var crate_m := MeshInstance3D.new()
		crate_m.name = "CarryCrateMesh"
		var cbm := BoxMesh.new()
		cbm.size = Vector3(0.44, 0.34, 0.44)
		crate_m.mesh = cbm
		crate_m.material_override = _std(Color("#b68652"), 0.85)
		crate_m.position = Vector3(0.0, 1.05, 0.38)
		crate_m.visible = false
		rig.add_child(crate_m)

		var spark_m := MeshInstance3D.new()
		spark_m.name = "RepairSparkMesh"
		var ssm := SphereMesh.new()
		ssm.radius = 0.07
		ssm.height = 0.14
		spark_m.mesh = ssm
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color("#48e8ff")
		smat.emission_enabled = true
		smat.emission = Color("#36dcff")
		smat.emission_energy_multiplier = 2.2
		spark_m.material_override = smat
		spark_m.position = Vector3(0.0, 0.68, 0.52)
		spark_m.visible = false
		rig.add_child(spark_m)

		# Spawn on solid base Wharf / Beach connected lattice so A* navigation always starts grounded
		var spawn_pos := FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 57.5) if job == "salvage" else (
			FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 20.0 + float(i % 3) * 6.0)
		)
		var saved_carry := str(r.get("carry_res", ""))
		var flying_now := active_flight_pilot_ids(save)
		var maint_now := active_maint_crew_ids(save)
		var sky_op_now := active_skycar_operator_ids(save)
		var sky_pax_now := active_skycar_passenger_ids(save)
		var rid_sync := str(r["id"])
		var is_flying := flying_now.has(rid_sync)
		var is_maint := (not is_flying) and maint_now.has(rid_sync)
		var is_sky_pax := (not is_flying) and (not is_maint) and sky_pax_now.has(rid_sync)
		var is_sky_op := (not is_flying) and (not is_maint) and (not is_sky_pax) and sky_op_now.has(rid_sync)
		if is_sky_pax:
			if skycars != null and skycars.has_method("passenger_world_pos"):
				spawn_pos = skycars.passenger_world_pos(rid_sync, save, bay_builder)
			else:
				spawn_pos = _skycar_seat_fallback_pos(rid_sync, save, bay_builder)
		else:
			var pio_pos := _pioneer_spawn_pos(rid_sync, save, bay_builder, sky_op_now, i)
			if pio_pos != Vector3.ZERO:
				spawn_pos = pio_pos
		crate_m.visible = (not saved_carry.is_empty()) and (not is_flying) and (not is_maint) and (not is_sky_pax) and (not is_sky_op)
		rig.visible = not is_flying
		rig.position = spawn_pos
		var init_state := "FLYING_ROUTE" if is_flying else (
			"MAINT_SERVICE" if is_maint else (
				"RIDING_SKYCAR" if is_sky_pax else (
					"SKYCAR_OPERATOR" if is_sky_op else ("BLOCKED_CARRY" if not saved_carry.is_empty() else "IDLE")
				)
			)
		)
		var init_task := ("Flying %s" % str((flying_now[rid_sync] as Dictionary).get("craft_id", "")).capitalize()) if is_flying else (
			("Servicing %s on Trestle" % str(maint_now[rid_sync]).capitalize()) if is_maint else (
				("Riding %s" % str((sky_pax_now[rid_sync] as Dictionary).get("line_name", "Skycar"))) if is_sky_pax else (
					("Operating %s" % str((sky_op_now[rid_sync] as Dictionary).get("name", "Skycar"))) if is_sky_op else (
						("Carrying %s" % saved_carry.capitalize()) if not saved_carry.is_empty() else "Ready"
					)
				)
			)
		)
		_crew_nodes.append({
			"id": rid_sync,
			"name": str(r.get("name", "Crew")),
			"node": rig,
			"anim": anim_player,
			"crate_mesh": crate_m,
			"spark_mesh": spark_m,
			"pos": spawn_pos,
			"yaw": 0.0,
			"job": job,
			"state": init_state,
			"task": init_task,
			"path": [],
			"path_idx": 0,
			"work_timer": 0.0,
			"target_pos": spawn_pos,
			"target_piece_id": "",
			"station_piece_id": "",
			"source_eid": "",
			"target_label": "",
			"carry_res": saved_carry,
			"unreachable_msg": "",
			"bed_blocked": false,
			"stationed": false,
			"deliveries": 0,
			"repairs": 0,
			"lift_rides": 0,
			"skycar_rides": 0,
			"commute_leg": 0,
			"commute_wait": 0.0,
			"suppers": 0,
			"last_supper_shift": -1,
			"patrol_idx": i,
		})
	if _npr != null:
		_npr.convert_subtree(_crew_root)

## Computes the dynamic open-water mooring berth alongside the player's actual built Fuel Dock / Tavern!
## Always stays in deep open cove water seaward of First Light Beach (never beaching floats on sand!).
func active_dock_pos(bay_builder) -> Vector3:
	if bay_builder != null:
		for tag in ["fuel", "tavern", "market"]:
			for rec in bay_builder.pieces_with_tag(tag):
				var p: Vector3 = rec["pos"]
				if Vector2(p.x - FirstLightBay.CENTER.x, p.z - FirstLightBay.CENTER.z).length() > 350.0:
					continue
				# If built inland on First Light Beach (z > +38), moor off the sheltered west T-head in deep cove water!
				if p.z > FirstLightBay.CENTER.z + 38.0:
					return VISITOR_DOCK_POS
				var side_x := -10.5 if p.x <= FirstLightBay.CENTER.x else 10.5
				var dock_z := minf(p.z - 9.0, FirstLightBay.CENTER.z + 28.0)
				return Vector3(p.x + side_x, 0.85, dock_z)
	return VISITOR_DOCK_POS

## Returns the visiting captain's live trade manifest with rotating home-port demand & Market Hall bonuses!
func active_trades(bay_builder = null) -> Array[Dictionary]:
	var cap: Dictionary = VISITORS[visitor_idx % VISITORS.size()]
	var demand_id := str(cap.get("demand_id", ""))
	var demand_bonus := int(cap.get("demand_bonus", 0))
	var has_market: bool = _count_inner_with_tag(bay_builder, "market") >= 1
	var has_wh: bool = _count_inner_with_tag(bay_builder, "warehouse") >= 1
	var out: Array[Dictionary] = []
	for t in TRADES:
		var tid := str(t["id"])
		var base_p := int(t["scrip"])
		var bonus := demand_bonus if tid == demand_id else 0
		var mkt_mult := 1.0 + (0.20 if has_market else 0.0) + (0.10 if has_wh else 0.0)
		var final_p := roundi(float(base_p + bonus) * mkt_mult)
		var lbl := str(t["label"])
		if bonus > 0:
			lbl += " [HIGH DEMAND]"
		out.append({
			"id": tid,
			"key": int(t["key"]),
			"label": lbl,
			"inputs": (t["inputs"] as Dictionary).duplicate(),
			"scrip": final_p,
			"high_demand": bonus > 0,
		})
	return out

func _visitor_called(bay_builder) -> bool:
	if bay_builder == null:
		return false
	return _count_inner_with_tag(bay_builder, "fuel") >= 1 or _count_inner_with_tag(bay_builder, "tavern") >= 1

func step(dt: float, clock: float, save, bay_builder, bay_node, raids = null, logistics = null, forecast := {}, skycars = null, industry = null) -> void:
	last_job_msg = ""
	last_radio_speaker = ""
	last_radio_line = ""
	evaluate_tier(save, bay_builder, bay_node)
	if save != null and _crew_nodes.size() != save.residents.size():
		sync_residents(save, bay_builder, skycars)
	var cur_sig := _nav_signature(bay_builder, save)
	if nav_graph == null or nav_graph.nodes.is_empty() or cur_sig != _last_nav_sig:
		rebuild_nav_graph(bay_node, bay_builder, save)
	_step_flying_map = active_flight_pilot_ids(save)
	_step_maint_map = active_maint_crew_ids(save)
	_step_sky_pax_map = active_skycar_passenger_ids(save)
	_step_sky_op_map = active_skycar_operator_ids(save)
	_in_step = true
	# Sprint MA-5: Hand off any passengers who just disembarked a Skycar cabin onto the destination Boarding Platform!
	if skycars != null and skycars.has_method("consume_disembarked_events"):
		var disembarks: Array = skycars.consume_disembarked_events()
		for ev in disembarks:
			var ev_rid := str((ev as Dictionary).get("rid", ""))
			for cn_d in _crew_nodes:
				if str(cn_d.get("id", "")) != ev_rid:
					continue
				# Smooth physical gangway step-out from cabin doorway onto Boarding Platform (ZERO 1-tick teleport!)
				var dest_ev: Vector3 = ev["pos"] as Vector3
				cn_d["disembark_target"] = dest_ev
				cn_d["disembark_active"] = true
				var rn_d: Node3D = cn_d.get("node") as Node3D
				if rn_d != null and is_instance_valid(rn_d):
					rn_d.visible = not bool(cn_d.get("frontier_hidden", false))
				var has_carry := not str(cn_d.get("carry_res", "")).is_empty()
				if bool(ev.get("completed_crossing", false)):
					cn_d["skycar_rides"] = int(cn_d.get("skycar_rides", 0)) + 1
					var p_arr: Array = cn_d.get("path", []) as Array
					var p_i := int(cn_d.get("path_idx", 0))
					if p_i < p_arr.size() and str((p_arr[p_i] as Dictionary).get("edge_kind", "")) == "skycar":
						cn_d["path_idx"] = p_i + 1
					if has_carry:
						cn_d["commute_active"] = false
						cn_d["state"] = "CARRYING" if int(cn_d.get("path_idx", 0)) < p_arr.size() else "BLOCKED_CARRY"
					elif bool(cn_d.get("commute_active", false)):
						cn_d["state"] = "SKYCAR_COMMUTE"
					else:
						cn_d["state"] = "WALKING" if int(cn_d.get("path_idx", 0)) < p_arr.size() else "IDLE"
					cn_d["task"] = "Stepping onto Skycar Platform"
				else:
					# Safely recalled back to origin terminal during squall or evacuation!
					cn_d["path"] = []
					cn_d["path_idx"] = 0
					cn_d["commute_active"] = false
					cn_d["state"] = "BLOCKED_CARRY" if has_carry else "IDLE"
					cn_d["task"] = ("Holding %s (Skycar closed)" % str(cn_d.get("carry_res", "")).capitalize()) if has_carry else "Safely disembarked (Skycar closed)"
				break
	var cur_nav_rev: int = int(nav_graph.revision) if nav_graph != null else -1
	var cur_topo_rev: int = int(bay_builder.topology_revision) if (bay_builder != null and bay_builder.get("topology_revision") != null) else -1
	if cur_nav_rev != _bed_cache_nav_rev or cur_topo_rev != _bed_cache_topo_rev or cur_nav_rev < 0:
		_cached_bed_survey = bed_survey(bay_builder)
		_bed_cache_nav_rev = cur_nav_rev
		_bed_cache_topo_rev = cur_topo_rev
	_step_fish_seller(dt, clock, save, bay_builder)
	_step_bed_accessibility(save)
	_step_shift_clock(clock, save, bay_builder, bay_node)
	_step_dry_hook_prompt(clock, save, forecast, logistics, bay_node, bay_builder)

	var attract := _visitor_called(bay_builder)
	var live_berth := active_dock_pos(bay_builder)
	if visitor_state == "idle":
		if attract:
			visitor_state = "approaching"
			visitor_progress = 0.0
			visitor_trades_done = 0
			visitor_dock_target = live_berth
			var cap: Dictionary = VISITORS[visitor_idx % VISITORS.size()]
			_apply_visitor_livery(cap["hull_color"] as Color)
			if _plane_root != null:
				_plane_root.visible = true
	elif visitor_state == "approaching":
		visitor_dock_target = live_berth
		visitor_progress = minf(1.0, visitor_progress + dt * 0.14)  # ~7s scenic approach & splashdown!
		var p_start := visitor_dock_target + Vector3(68.0, 26.0, -155.0)
		var p_mid := visitor_dock_target + Vector3(14.0, 1.2, -55.0)
		if visitor_progress < 0.55:
			var t := visitor_progress / 0.55
			visitor_pos = p_start.lerp(p_mid, t)
		else:
			var t := (visitor_progress - 0.55) / 0.45
			visitor_pos = p_mid.lerp(visitor_dock_target, t)
		visitor_yaw = atan2(-(visitor_dock_target.x - visitor_pos.x), visitor_dock_target.z - visitor_pos.z) + PI
		if visitor_progress >= 1.0:
			visitor_state = "docked"
			visitor_timer = 0.0
	elif visitor_state == "docked":
		visitor_dock_target = live_berth
		visitor_timer += dt
		visitor_pos = visitor_dock_target + Vector3(0.0, sin(clock * 1.9) * 0.09, 0.0)
		visitor_yaw = 0.32
	elif visitor_state == "departing":
		visitor_progress = minf(1.0, visitor_progress + dt * 0.22)
		visitor_pos = visitor_dock_target.lerp(visitor_dock_target + Vector3(-95.0, 32.0, -180.0), visitor_progress)
		visitor_yaw = 0.48
		if visitor_progress >= 1.0:
			visitor_state = "idle"
			visitor_trades_done = 0
			visitor_idx = (visitor_idx + 1) % VISITORS.size()
			if _plane_root != null:
				_plane_root.visible = false

	if _plane_root != null and _plane_root.visible:
		_plane_root.position = visitor_pos
		_plane_root.rotation = Vector3(0.0, -visitor_yaw, sin(clock * 1.4) * 0.03)
		var spin := 1.4 if visitor_state == "docked" else 28.0
		for p in _plane_props:
			p.rotation.z += dt * spin

	for ci in _crew_nodes.size():
		_step_resident_ai(_crew_nodes[ci], ci, dt, clock, save, bay_builder, bay_node, raids, logistics, skycars, industry)
	_in_step = false

func _step_fish_seller(dt: float, clock: float, save, bay_builder) -> void:
	if save == null:
		return
	var harbour_active: bool = bay_builder != null and int(bay_builder.completed_count()) >= 1
	var away_pos := FISH_SELLER_POS + Vector3(48.0, 0.0, -58.0)
	var rc: Dictionary = save.reef_circuit
	var reef_delayed := bool(rc.get("missed_delivery", false))
	if fish_seller_state == "away":
		if harbour_active and clock >= float(save.fish_seller_next_clock) and not reef_delayed:
			if int(save.fish_seller_stock) <= 0:
				var extra_ord := mini(2, (save.settled_households as Array).size())
				var fl_hs: Dictionary = save.hub_states.get("far_lantern", {})
				if bool(fl_hs.get("second_pontoon", false)) or str(fl_hs.get("berth_priority", "unassigned")) == "ferry":
					extra_ord = mini(2, extra_ord + 1)
				var want := mini(4, 2 + extra_ord)
				var atoll_avail := maxi(0, int(rc.get("atoll_baskets", 4)))
				var drawn := mini(want, atoll_avail)
				rc["atoll_baskets"] = maxi(0, atoll_avail - drawn)
				save.reef_circuit = rc
				save.fish_seller_stock = drawn
			if int(save.fish_seller_stock) > 0:
				fish_seller_state = "approaching"
				fish_seller_progress = 0.0
				fish_seller_pos = away_pos
				if _fish_skiff_root != null:
					_fish_skiff_root.visible = true
	elif fish_seller_state == "approaching":
		fish_seller_progress = minf(1.0, fish_seller_progress + dt * 0.28)
		fish_seller_pos = away_pos.lerp(FISH_SELLER_POS, fish_seller_progress)
		if fish_seller_progress >= 1.0:
			fish_seller_state = "docked"
	elif fish_seller_state == "docked":
		fish_seller_pos = FISH_SELLER_POS + Vector3(0.0, sin(clock * 2.1) * 0.07, 0.0)
		if int(save.fish_seller_stock) <= 0:
			fish_seller_state = "departing"
			fish_seller_progress = 0.0
			save.fish_seller_next_clock = clock + FISH_SELLER_RESTOCK_S
	elif fish_seller_state == "departing":
		fish_seller_progress = minf(1.0, fish_seller_progress + dt * 0.28)
		fish_seller_pos = FISH_SELLER_POS.lerp(away_pos, fish_seller_progress)
		if fish_seller_progress >= 1.0:
			fish_seller_state = "away"
			if _fish_skiff_root != null:
				_fish_skiff_root.visible = false
	if _fish_skiff_body != null:
		_fish_skiff_body.collision_layer = Contact.LAYER if (_fish_skiff_root != null and _fish_skiff_root.visible) else 0
	if _fish_skiff_root != null and _fish_skiff_root.visible:
		_fish_skiff_root.position = fish_seller_pos
		var yaw_sk := -0.35 if fish_seller_state == "docked" else (0.65 if fish_seller_state == "departing" else -2.35)
		_fish_skiff_root.rotation = Vector3(sin(clock * 1.6) * 0.03, yaw_sk, cos(clock * 1.9) * 0.04)
		if _fish_skiff_label != null:
			if fish_seller_state == "docked":
				_fish_skiff_label.text = "REEF FISH SKIFF [F]\n%d Basket%s (%d scrip / %d Wood)" % [
					save.fish_seller_stock, "s" if save.fish_seller_stock != 1 else "", FISH_BASKET_SCRIP, FISH_BASKET_WOOD
				]
			else:
				_fish_skiff_label.text = "REEF FISH SKIFF\n%s" % ("ARRIVING" if fish_seller_state == "approaching" else "HEADING TO REEF")

func _resident_bed_status(save) -> Array[Dictionary]:
	var b_positions: Array = _cached_bed_survey.get("bunk_positions", [])
	var hh_bldg: Dictionary = {}
	for hh_raw in save.settled_households:
		var hh: Dictionary = hh_raw
		hh_bldg[str(hh.get("id", ""))] = str(hh.get("building_id", ""))
	# Build per-slot list of {piece_id, name, accessible} in exact building order (fuel/tavern/shack/bunkhouse)
	var slots: Array[Dictionary] = []
	for bp_raw in b_positions:
		var bp: Dictionary = bp_raw
		var n_b := int(bp.get("beds", 0))
		for _k in n_b:
			slots.append({
				"piece_id": str(bp.get("piece_id", "")),
				"name": str(bp.get("name", "Crew Bunkhouse")),
				"accessible": bool(bp.get("accessible", true)),
				"used": false,
			})
	var res_out: Array[Dictionary] = []
	res_out.resize(save.residents.size())
	var pioneers := active_pioneer_crew_ids(save)
	# Pass 0: Frontier Pioneer crew live & provision on their claimed Frontier Hold (never consume First Light bunks or flag broken inner-Bay paths!)
	for i in save.residents.size():
		var rid_p := str((save.residents[i] as Dictionary).get("id", ""))
		if pioneers.has(rid_p):
			res_out[i] = {"has_bed": true, "bname": "Frontier Hold", "pioneer": true}
	# Pass 1: Bind settled households directly to their assigned bunkhouse building_id if present!
	for i in save.residents.size():
		if not (res_out[i] as Dictionary).is_empty():
			continue
		var rid := str((save.residents[i] as Dictionary).get("id", ""))
		var want_pid := str(hh_bldg.get(rid, ""))
		if not want_pid.is_empty():
			for sl in slots:
				if not bool(sl["used"]) and str(sl["piece_id"]) == want_pid:
					sl["used"] = true
					res_out[i] = {"has_bed": bool(sl["accessible"]), "bname": str(sl["name"])}
					break
	# Pass 2: Assign remaining residents to remaining slots (preserving index order -> Maren gets fuel dock slot 0!)
	for i in save.residents.size():
		if not (res_out[i] as Dictionary).is_empty():
			continue
		var assigned := false
		for sl in slots:
			if not bool(sl["used"]):
				sl["used"] = true
				res_out[i] = {"has_bed": bool(sl["accessible"]), "bname": str(sl["name"])}
				assigned = true
				break
		if not assigned:
			var bnames: Array = _cached_bed_survey.get("blocked_names", [])
			res_out[i] = {"has_bed": false, "bname": str(bnames[0]) if not bnames.is_empty() else "Crew Bunkhouse"}
	return res_out

func _step_bed_accessibility(save) -> void:
	if save == null:
		return
	var b_status := _resident_bed_status(save)
	for i in mini(save.residents.size(), _crew_nodes.size()):
		var r: Dictionary = save.residents[i]
		var cn: Dictionary = _crew_nodes[i]
		var cid := str(r["id"])
		var bs: Dictionary = b_status[i] if i < b_status.size() else {"has_bed": false, "bname": "Crew Bunkhouse"}
		var lost_bed: bool = not bool(bs.get("has_bed", true))
		var bname := str(bs.get("bname", "Crew Bunkhouse"))
		var was_blocked := bool(cn.get("bed_blocked", false))
		var mem: Dictionary = save.person_memory.get(cid, {})
		var persisted_broken := bool(mem.get("bed_path_broken", false))
		cn["bed_blocked"] = lost_bed
		if lost_bed:
			if not persisted_broken:
				# Preserve any pre-existing meal short_shift / shift_cause so fixing the bridge never erases missed supper!
				mem["prev_meal_short"] = bool(r.get("short_shift", false))
				mem["prev_meal_cause"] = str(r.get("shift_cause", ""))
				mem["bed_path_broken"] = true
				mem["broken_bed_name"] = bname
				save.person_memory[cid] = mem
				if last_job_msg.is_empty():
					last_job_msg = "%s: \"Can't reach my bunk at %s — working short shift until the walkway's rebuilt!\"" % [str(r["name"]), bname]
			r["short_shift"] = true
			r["shift_cause"] = "Bed path to %s broken — rebuild walkway" % bname
		elif was_blocked or persisted_broken:
			# Recover cleanly even after cold reload or sync_residents()!
			mem["bed_path_broken"] = false
			mem["bed_path_repaired"] = true
			var prev_s := bool(mem.get("prev_meal_short", false))
			var prev_c := str(mem.get("prev_meal_cause", ""))
			mem.erase("prev_meal_short")
			mem.erase("prev_meal_cause")
			save.person_memory[cid] = mem
			if str(r.get("shift_cause", "")).begins_with("Bed path"):
				r["short_shift"] = prev_s
				if prev_c.is_empty():
					r.erase("shift_cause")
				else:
					r["shift_cause"] = prev_c
			if last_job_msg.is_empty():
				last_job_msg = "%s: \"Walkway to my bunk's back — ready for a full shift!\"" % str(r["name"])

func _step_shift_clock(clock: float, save, bay_builder, bay_node) -> void:
	if save == null:
		return
	var guard := 0
	while clock >= float(save.shift_next_clock) and guard < 4:
		guard += 1
		save.shift_index = int(save.shift_index) + 1
		save.shift_next_clock = float(save.shift_next_clock) + SHIFT_SECONDS
		_resolve_shift_rollover(clock, save, bay_builder, bay_node)

func _resolve_shift_rollover(clock: float, save, bay_builder, _bay_node) -> void:
	BayOutposts.restock_shift_outposts(save)
	BaySkyHarbour.restock_shift_buyers(save)
	FrontierContent.restock_shift_frontier(save)
	var n_res: int = (save.residents as Array).size()
	var acc: int = int(_cached_bed_survey.get("accessible_beds", 0))
	var blocked: int = int(_cached_bed_survey.get("blocked_beds", 0))
	var has_kitchen: bool = has_reachable_tavern(bay_builder)
	# Settled households add +1 basket order every 2 shifts!
	var hh_extra_meals := 0
	for hh_raw in save.settled_households:
		var hh: Dictionary = hh_raw
		if int(save.shift_index) >= int(hh.get("basket_due_shift", 0)):
			hh["basket_due_shift"] = int(save.shift_index) + 2
			hh_extra_meals += 1
	# Step A: Staffed Tavern kitchen transforms 1 Fish Basket -> 4 meals as needed!
	var flying_at_shift := active_flight_pilot_ids(save)
	var pioneers_at_shift := active_pioneer_crew_ids(save)
	var home_res := 0
	for r_h in save.residents:
		var rh_id := str((r_h as Dictionary).get("id", ""))
		if not flying_at_shift.has(rh_id) and not pioneers_at_shift.has(rh_id):
			home_res += 1
	var meal_need := maxi(1, home_res + hh_extra_meals) if home_res > 0 else hh_extra_meals
	while has_kitchen and int(save.tavern_meals) < meal_need and int(save.fish_baskets) >= 1 and int(save.tavern_meals) <= 32 - MEALS_PER_BASKET:
		save.fish_baskets -= 1
		save.tavern_meals = mini(32, int(save.tavern_meals) + MEALS_PER_BASKET)
	# Step B: Protected first hand + meal allocation for grounded home workers (away pilots & Frontier Pioneers self-provision on station!)
	var b_status := _resident_bed_status(save)
	var meals_served := 0
	var uncovered := 0
	for i in n_res:
		var r: Dictionary = save.residents[i]
		var has_bed: bool = bool((b_status[i] as Dictionary).get("has_bed", false)) if i < b_status.size() else (i < acc)
		var cid_r := str(r.get("id", ""))
		if flying_at_shift.has(cid_r) or pioneers_at_shift.has(cid_r):
			# Away on active flight or stationed on Frontier Hold: never deduct home Tavern meals or flag broken First Light bed path!
			continue
		var rmem: Dictionary = save.person_memory.get(cid_r, {})
		if i == 0:
			# Protected first dock hand self-provisions when no kitchen yet!
			if has_kitchen and int(save.tavern_meals) >= 1 and has_bed:
				save.tavern_meals -= 1
				meals_served += 1
				r["short_shift"] = false
				r.erase("shift_cause")
			elif not has_bed:
				r["short_shift"] = true
				r["shift_cause"] = "Bed path broken — rebuild walkway"
				rmem["prev_meal_short"] = false
				rmem["prev_meal_cause"] = ""
				uncovered += 1
			else:
				r["short_shift"] = false
				r["shift_cause"] = "Self-provisioned (first hand)"
				if has_kitchen:
					uncovered += 1
		else:
			if has_kitchen and int(save.tavern_meals) >= 1 and has_bed:
				save.tavern_meals -= 1
				meals_served += 1
				r["short_shift"] = false
				r.erase("shift_cause")
			else:
				r["short_shift"] = true
				uncovered += 1
				if not has_bed:
					var m_short := (not has_kitchen) or int(save.tavern_meals) < 1
					rmem["prev_meal_short"] = m_short
					rmem["prev_meal_cause"] = ("Short shift — build Slipway Tavern for meals" if not has_kitchen else "Short shift — supper skipped (buy fish baskets)") if m_short else ""
					r["shift_cause"] = "Bed path broken — rebuild walkway"
				elif not has_kitchen:
					r["shift_cause"] = "Short shift — build Slipway Tavern for meals"
				else:
					r["shift_cause"] = "Short shift — supper skipped (buy fish baskets)"
		if not rmem.is_empty():
			save.person_memory[cid_r] = rmem
	# Consume settled household extra basket-order meals (every 2 shifts) before spare visitor portions!
	var hh_served := mini(hh_extra_meals, int(save.tavern_meals)) if has_kitchen else 0
	if hh_served > 0:
		save.tavern_meals -= hh_served
	# Spare meals serve visiting hands (only when Tavern kitchen is actually operating!)
	last_shift_visitor_meals = mini(2, int(save.tavern_meals)) if has_kitchen else 0
	if last_shift_visitor_meals > 0:
		save.tavern_meals -= last_shift_visitor_meals
	# Step C: Served vs Missed shift streak & Commuter Settlement Offer!
	var shift_served: bool = (home_res > 0) and has_kitchen and meals_served >= home_res and blocked == 0 and uncovered == 0
	if shift_served:
		save.served_shifts_streak = int(save.served_shifts_streak) + 1
		save.missed_shifts_streak = 0
		last_shift_summary = "Shift #%d served (%d crew fed, %d visitor portions · streak %d)." % [save.shift_index, meals_served, last_shift_visitor_meals, save.served_shifts_streak]
		var fl_hs_c: Dictionary = save.hub_states.get("far_lantern", {})
		var fl_ferry_on := bool(fl_hs_c.get("second_pontoon", false)) or str(fl_hs_c.get("berth_priority", "")) == "ferry"
		var need_streak := 1 if fl_ferry_on else 2
		if int(save.served_shifts_streak) >= need_streak and n_res < acc:
			var cur_pc: Dictionary = save.pending_commuter
			var cur_st := str(cur_pc.get("status", ""))
			if cur_pc.is_empty() or cur_st == "deferred" or cur_st == "commuter_route":
				var excl := str(cur_pc.get("id", "")) if cur_st == "commuter_route" else ""
				var cand := _next_commuter_candidate(save, excl)
				if not cand.is_empty():
					save.pending_commuter = {
						"id": str(cand["id"]),
						"name": str(cand["name"]),
						"role": str(cand["role"]),
						"job": str(cand["job"]),
						"status": "offered",
					}
					last_job_msg = "%s arrived%s and asks to settle into a spare bunk! Open [T] to Accept, Defer, or Keep Commuter Route." % [str(cand["name"]), " via Far Lantern Public Ferry" if fl_ferry_on else " after 2 served shifts"]
					last_radio_speaker = "nora" if str(cand["id"]) == "commuter_nora" else "porter_bram"
					last_radio_line = ("Caught the Far Lantern Public Ferry over for supper — mind if I settle into a spare bunk above the slip? Check [T]." if fl_ferry_on else "Two steady suppers and a warm bunk open — mind if I settle in above the slip? Check the Visitor Board [T].")
	elif home_res > 0:
		save.served_shifts_streak = 0
		save.missed_shifts_streak = int(save.missed_shifts_streak) + 1
		last_shift_summary = "Shift #%d short (%d uncovered · streak missed %d — no eviction)." % [save.shift_index, uncovered, save.missed_shifts_streak]
		if int(save.missed_shifts_streak) >= 2:
			if str((save.pending_commuter as Dictionary).get("status", "")) == "offered":
				save.pending_commuter = {}
			if last_job_msg.is_empty():
				last_job_msg = "2 missed shifts — new settlement moves paused & neighbour relief launch covering short shift (existing crew stay!)."
	# Also ensure fish seller returns cleanly on shift change if away!
	if fish_seller_state == "away" and clock >= float(save.fish_seller_next_clock) - 5.0:
		save.fish_seller_next_clock = minf(float(save.fish_seller_next_clock), clock)

func _step_dry_hook_prompt(clock: float, save, forecast: Dictionary, logistics, bay_node, bay_builder) -> void:
	if save == null or forecast.is_empty():
		return
	if not has_resident_id(save, "crew_maren"):
		return
	var cur: Dictionary = save.chapters.get("dry_hook", {})
	var st := str(cur.get("state", "unseen"))
	if st != "unseen":
		return
	# If sheltered cargo ALREADY moved in rain before Maren joined, jump straight to acknowledgement (HARBOUR.md:41)!
	var hf: Dictionary = save.person_memory.get("harbour_facts", {})
	var early_m := str(hf.get("early_rain_method", ""))
	if not early_m.is_empty():
		on_sheltered_rain_transfer(early_m, clock, save, bay_node, bay_builder)
		return
	var rain_soon := bool(forecast.get("forecast_soon", false))
	var raining := bool(forecast.get("raining", false))
	var has_work := logistics != null and (not (logistics.links as Array).is_empty() or not (logistics.crane_states as Dictionary).is_empty())
	var already_sheltered: bool = logistics != null and logistics.has_method("has_sheltered_active_transfer") and bool(logistics.has_sheltered_active_transfer(bay_builder))
	# If rain is already falling AND the player already built a sheltered line, leave 'unseen' so transfer arrival fires early acknowledgement!
	if (rain_soon or (raining and not already_sheltered)) and has_work:
		save.chapters["dry_hook"] = {"state": "active", "method": "", "commissioned_clock": 0.0}
		last_radio_speaker = "maren"
		last_radio_line = "Rain squall's making up — exposed hooks slow down in the wet. Roof a pier over a davit or run cargo up a cliff lift in the rain, and I'll keep it moving."
		if last_job_msg.is_empty():
			last_job_msg = "Maren: \"Rain squall coming — cover a davit pier or run cargo on a cliff lift in the rain!\""

func _set_resident_clip(cn: Dictionary, clip_name: String, dt: float) -> void:
	var ap: AnimationPlayer = cn.get("anim", null) as AnimationPlayer
	if ap == null or not is_instance_valid(ap):
		return
	var target := clip_name if ap.has_animation(clip_name) else ("Walk_Loop" if ap.has_animation("Walk_Loop") else "Idle_Loop")
	if ap.has_animation(target) and ap.current_animation != target:
		ap.play(target)
	ap.advance(dt * (1.25 if target == "Sprint_Loop" else 1.0))

func _assign_path(cn: Dictionary, goal_pos: Vector3, allow_skycar := true) -> bool:
	if nav_graph == null:
		return false
	var p: Array[Dictionary] = nav_graph.find_path(cn["pos"] as Vector3, goal_pos, true, allow_skycar)
	if p.is_empty():
		return false
	cn["path"] = p
	cn["path_idx"] = 0
	cn["target_pos"] = goal_pos
	return true

func _follow_path(cn: Dictionary, dt: float, speed: float, save = null, bay_builder = null, skycars = null, clock := 0.0) -> bool:
	var path: Array = cn["path"]
	var idx: int = int(cn["path_idx"])
	if path.is_empty() or idx >= path.size():
		return true
	var wp: Dictionary = path[idx]
	var target: Vector3 = wp["pos"]
	var ekind := str(wp.get("edge_kind", "walk"))
	if ekind == "skycar":
		if skycars == null or save == null:
			cn["path"] = []
			cn["path_idx"] = 0
			return false
		var lid := str(wp.get("line_id", ""))
		var from_st := str(wp.get("from_station_pid", ""))
		var rid := str(cn.get("id", ""))
		var bres: Dictionary = skycars.request_board(lid, from_st, rid, save, bay_builder, clock)
		if bool(bres.get("ok", false)):
			cn["state"] = "RIDING_SKYCAR"
			cn["task"] = "Riding %s" % str(bres.get("line_name", "Skycar"))
			cn["stationed"] = false
			cn["station_piece_id"] = ""
			return false
		if bool(bres.get("wait", false)):
			cn["state"] = "SKYCAR_WAITING"
			cn["task"] = "Waiting at Skycar Boarding Platform"
			return false
		# Line closed or unavailable — abandon path cleanly so resident replans without teleporting or losing carried cargo!
		cn["path"] = []
		cn["path_idx"] = 0
		cn["state"] = "BLOCKED_CARRY" if not str(cn.get("carry_res", "")).is_empty() else "IDLE"
		return false
	var pos: Vector3 = cn["pos"]
	var delta := target - pos
	var dist := delta.length()
	var move_spd := 5.4 if ekind in ["lift", "funicular"] else (2.8 if ekind == "climb" else speed)
	if ekind == "lift":
		cn["state"] = "RIDING_LIFT"
	if dist <= move_spd * dt + 0.14:
		cn["pos"] = target
		if ekind == "lift":
			cn["lift_rides"] = int(cn.get("lift_rides", 0)) + 1
		cn["path_idx"] = idx + 1
		return int(cn["path_idx"]) >= path.size()
	var step_v := delta / dist * (move_spd * dt)
	cn["pos"] = pos + step_v
	if Vector2(delta.x, delta.z).length() > 0.05:
		cn["yaw"] = atan2(delta.x, delta.z)
	return false

func _nearest_reachable_piece(from_pos: Vector3, bay_builder, tags: Array, exclude_kits: Array = []) -> Dictionary:
	if bay_builder == null or nav_graph == null:
		return {}
	var from_frontier := Vector2(from_pos.x, from_pos.z).length() >= 4000.0
	var best_rec := {}
	var best_path: Array[Dictionary] = []
	var best_len := 99999.0
	var first_any := {}
	for t in tags:
		for rec in bay_builder.pieces_with_tag(t):
			if not exclude_kits.is_empty() and str(rec.get("kit_id", "")) in exclude_kits:
				continue
			var rp_chk: Vector3 = rec["pos"]
			var rec_frontier := Vector2(rp_chk.x, rp_chk.z).length() >= 4000.0
			if rec_frontier != from_frontier:
				continue
			if from_frontier and rp_chk.distance_to(from_pos) > 450.0:
				var both_lm := LanternmouthTerrain.is_in_bounds(from_pos, 40.0) and LanternmouthTerrain.is_in_bounds(rp_chk, 40.0)
				if not both_lm:
					continue
			if first_any.is_empty():
				first_any = rec
			var p: Array[Dictionary] = nav_graph.find_path(from_pos, rp_chk)
			if not p.is_empty():
				var d := float(p.size())
				if d < best_len:
					best_len = d
					best_rec = rec
					best_path = p
	return {"rec": best_rec, "path": best_path, "any": first_any}

static func _mechanic_has_work(bay_builder) -> bool:
	if bay_builder == null:
		return false
	for p in bay_builder.placed:
		var pp: Vector3 = p.get("pos", Vector3.ZERO)
		if Vector2(pp.x, pp.z).length() >= 4000.0:
			continue
		if str(p.get("state", "complete")) == "staged":
			if bay_builder.site_materials_ready(p):
				return true
			continue
		var kp: Resource = KitCatalog.get_piece(str(p["kit_id"]))
		var mhp: int = int(kp.max_hp) if kp != null else 120
		if int(p.get("hp", mhp)) < mhp:
			return true
	return false

func _piece_display_name(rec: Dictionary) -> String:
	var kp: Resource = KitCatalog.get_piece(str(rec.get("kit_id", "")))
	if kp != null:
		return str(kp.display_name)
	return str(rec.get("kit_id", "Structure")).replace("_", " ").capitalize()

func _step_resident_ai(cn: Dictionary, idx: int, dt: float, clock: float, save, bay_builder, bay_node, raids, logistics, skycars = null, industry = null) -> void:
	var job := str(cn["job"])
	var pos: Vector3 = cn["pos"]
	var crate_m: MeshInstance3D = cn.get("crate_mesh") as MeshInstance3D
	var spark_m: MeshInstance3D = cn.get("spark_mesh") as MeshInstance3D
	var rig_node: Node3D = cn.get("node") as Node3D
	var clip := "Idle_Loop"
	if spark_m != null:
		spark_m.visible = false
	# Sprint 07 + MA-5 · Exclusive active duty: Flight pilot, Hangar maint mechanic, Skycar passenger, or Skycar operator!
	var rid_ai := str(cn.get("id", ""))
	var flying_map := _step_flying_map if _in_step else active_flight_pilot_ids(save)
	var maint_map := _step_maint_map if _in_step else active_maint_crew_ids(save)
	var sky_pax_map := _step_sky_pax_map if _in_step else active_skycar_passenger_ids(save)
	var sky_op_map := _step_sky_op_map if _in_step else active_skycar_operator_ids(save)
	if flying_map.has(rid_ai):
		var rt_f: Dictionary = flying_map[rid_ai]
		cn["stationed"] = false
		cn["station_piece_id"] = ""
		cn["state"] = "FLYING_ROUTE"
		cn["task"] = "Flying %s -> %s (%s)" % [str(rt_f.get("craft_id", "")).capitalize(), str(rt_f.get("hub_id", "")).capitalize(), str(rt_f.get("stage", "outbound"))]
		if crate_m != null:
			crate_m.visible = false
		if rig_node != null and is_instance_valid(rig_node):
			rig_node.visible = false
		return
	elif maint_map.has(rid_ai):
		cn["stationed"] = false
		cn["station_piece_id"] = ""
		cn["state"] = "MAINT_SERVICE"
		cn["task"] = "Servicing %s on Maintenance Trestle" % str(maint_map[rid_ai]).capitalize()
		if crate_m != null:
			crate_m.visible = false
		if spark_m != null:
			spark_m.visible = true
		if rig_node != null and is_instance_valid(rig_node):
			rig_node.visible = true
			var hangars_m: Array = bay_builder.pieces_with_tag("hangar") if bay_builder != null else []
			if not hangars_m.is_empty():
				var hp_m: Vector3 = (hangars_m[0] as Dictionary)["pos"]
				var hy_m := -float((hangars_m[0] as Dictionary).get("yaw", 0.0))
				var work_p := hp_m + Vector3(-7.6, 0.0, -2.05).rotated(Vector3.UP, hy_m)
				cn["pos"] = work_p
				# aviator.glb faces +Z; facing hy_m looks directly toward the suspended hull at local z=+0.6!
				cn["yaw"] = hy_m
				rig_node.position = work_p
				rig_node.rotation.y = float(cn["yaw"])
		_set_resident_clip(cn, "Fixing_Kneeling", dt)
		return
	elif sky_pax_map.has(rid_ai):
		# Real-time physical seat lock inside moving Skycar cabin (smooth step-in during dwell, zero teleporting!)
		cn["stationed"] = false
		cn["station_piece_id"] = ""
		cn["state"] = "RIDING_SKYCAR"
		cn["task"] = "Riding %s" % str((sky_pax_map[rid_ai] as Dictionary).get("line_name", "Skycar"))
		if crate_m != null:
			crate_m.visible = false
		if skycars != null and skycars.has_method("passenger_world_pos"):
			var seat_p: Vector3 = skycars.passenger_world_pos(rid_ai, save, bay_builder)
			var cur_p_sc: Vector3 = cn["pos"]
			var cab_st_sc := str((sky_pax_map[rid_ai] as Dictionary).get("cabin_state", "in_transit"))
			# Smoothly walk into cabin doorway ONLY while docked; once airborne/moving, lock cleanly to cabin seat (zero mid-air trailing lag!)
			if cab_st_sc in ["docked_a", "docked_b"] and cur_p_sc.distance_to(seat_p) <= 12.0 and cur_p_sc.distance_to(seat_p) > 0.35:
				var d_sc := seat_p - cur_p_sc
				var mv_sc := minf(d_sc.length(), maxf(6.5, d_sc.length() * 2.5) * dt)
				cn["pos"] = cur_p_sc + d_sc.normalized() * mv_sc
				if Vector2(d_sc.x, d_sc.z).length() > 0.05:
					cn["yaw"] = atan2(d_sc.x, d_sc.z)
			else:
				cn["pos"] = seat_p
		if rig_node != null and is_instance_valid(rig_node):
			rig_node.visible = not bool(cn.get("frontier_hidden", false))
			rig_node.position = cn["pos"]
			rig_node.rotation.y = float(cn["yaw"])
		_set_resident_clip(cn, "Idle_Loop", dt)
		return
	elif sky_op_map.has(rid_ai):
		# Exclusive Skycar Drive Station operator shift (walks to Drive Station by footpath & mans controls!)
		var ln_op: Dictionary = sky_op_map[rid_ai]
		var st_a_rec: Dictionary = bay_builder.find_piece(str(ln_op.get("station_a_pid", ""))) if bay_builder != null else {}
		var st_b_rec: Dictionary = bay_builder.find_piece(str(ln_op.get("station_b_pid", ""))) if bay_builder != null else {}
		var op_target_rec := st_a_rec
		if not st_a_rec.is_empty() and nav_graph != null and nav_graph.find_path(pos, st_a_rec["pos"] as Vector3, true, false).is_empty() and not st_b_rec.is_empty():
			op_target_rec = st_b_rec
		cn["stationed"] = false
		cn["station_piece_id"] = str(op_target_rec.get("id", ""))
		cn["state"] = "SKYCAR_OPERATOR"
		if crate_m != null:
			crate_m.visible = false
		if not op_target_rec.is_empty():
			var op_pos: Vector3 = (op_target_rec["pos"] as Vector3) + Vector3(0.0, 0.42, 0.85)
			if pos.distance_to(op_pos) > 2.6:
				if (cn["path"] as Array).is_empty() or (cn["target_pos"] as Vector3).distance_to(op_pos) > 2.2:
					_assign_path(cn, op_pos, false)
				cn["task"] = "Walking to operate %s" % str(ln_op.get("name", "Skycar"))
				clip = "Walk_Loop"
				if not (cn["path"] as Array).is_empty():
					_follow_path(cn, dt, 4.4, save, bay_builder, null, clock)
			else:
				cn["task"] = "Operating %s" % str(ln_op.get("name", "Skycar"))
				clip = "Idle_Loop"
		if rig_node != null and is_instance_valid(rig_node):
			rig_node.visible = not bool(cn.get("frontier_hidden", false))
			rig_node.position = cn["pos"]
			rig_node.rotation.y = float(cn["yaw"])
		_set_resident_clip(cn, clip, dt)
		return
	elif str(cn.get("state", "")) in ["MAINT_SERVICE", "SKYCAR_OPERATOR", "RIDING_SKYCAR"]:
		var kept_mc := str(cn.get("carry_res", ""))
		if not kept_mc.is_empty():
			cn["state"] = "BLOCKED_CARRY"
			cn["task"] = "Carrying %s" % kept_mc.capitalize()
			if crate_m != null:
				crate_m.visible = true
		else:
			cn["state"] = "IDLE"
			cn["task"] = "Returned to wharf duty"
		cn["path"] = []
		cn["path_idx"] = 0
	if bool(cn.get("disembark_active", false)):
		var d_tgt: Vector3 = cn.get("disembark_target", pos) as Vector3
		var d_vec := d_tgt - pos
		var d_len := d_vec.length()
		var step_out := 5.8 * dt
		if d_len <= step_out + 0.12 or d_len > 16.0:
			cn["pos"] = d_tgt
			cn["disembark_active"] = false
		else:
			cn["pos"] = pos + (d_vec / d_len) * step_out
			if Vector2(d_vec.x, d_vec.z).length() > 0.05:
				cn["yaw"] = atan2(d_vec.x, d_vec.z)
			if rig_node != null and is_instance_valid(rig_node):
				rig_node.visible = not bool(cn.get("frontier_hidden", false))
				rig_node.position = cn["pos"]
				rig_node.rotation.y = float(cn["yaw"])
			_set_resident_clip(cn, "Walk_Loop", dt)
			return
	elif rig_node != null and is_instance_valid(rig_node) and not rig_node.visible and not bool(cn.get("frontier_hidden", false)):
		rig_node.visible = true
		cn["pos"] = WHARF_HOME_ANCHOR + Vector3(0.0, 0.0, float(idx) * 1.4)
		rig_node.position = cn["pos"]
		if str(cn.get("state", "")) == "FLYING_ROUTE":
			var kept_carry := str(cn.get("carry_res", ""))
			if not kept_carry.is_empty():
				cn["state"] = "BLOCKED_CARRY"
				cn["task"] = "Carrying %s" % kept_carry.capitalize()
				if crate_m != null:
					crate_m.visible = true
			else:
				cn["state"] = "IDLE"
				cn["task"] = "Relieved from flight"
			cn["path"] = []
			cn["path_idx"] = 0
	var r_rec: Dictionary = save.residents[idx] if (save != null and idx < save.residents.size()) else {}
	var is_short := bool(r_rec.get("short_shift", false)) or bool(cn.get("bed_blocked", false))
	var spd_scale := 0.65 if is_short else 1.0
	var raid_alarm := (raids != null and str(raids.state) in ["warning", "raid"] and str(raids.target_frontier_cid).is_empty())

	var on_frontier := Vector2(pos.x, pos.z).length() >= 4000.0
	var in_lm_res := LanternmouthTerrain.is_in_bounds(pos, 40.0)
	var pcrew_list: Array = (save.frontier_state as Dictionary).get("pioneer_crew", []) if (save != null and save.frontier_state is Dictionary) else []
	var is_pioneer := on_frontier or (rid_ai in pcrew_list)

	# LB-4 · Exclusive Lanternmouth Industrial Station tending (assigned Pioneer walks to their machine & runs it!)
	if in_lm_res and industry != null and industry.get("staffed_by") is Dictionary and bay_builder != null:
		var assigned_pid := ""
		var sby: Dictionary = industry.get("staffed_by") as Dictionary
		for st_pid in sby:
			if str(sby[st_pid]) == rid_ai:
				assigned_pid = str(st_pid)
				break
		if not assigned_pid.is_empty():
			var st_rec: Dictionary = bay_builder.find_piece(assigned_pid)
			if not st_rec.is_empty():
				var st_pos: Vector3 = (st_rec["pos"] as Vector3) + Vector3(0.0, 0.20, 1.35)
				var st_name := _piece_display_name(st_rec)
				var st_run := bool((industry.get("running_pids") as Dictionary).get(assigned_pid, false)) if industry.get("running_pids") is Dictionary else false
				cn["stationed"] = true
				cn["station_piece_id"] = assigned_pid
				if crate_m != null:
					crate_m.visible = false
				if pos.distance_to(st_pos) > 2.4:
					if (cn["path"] as Array).is_empty() or (cn["target_pos"] as Vector3).distance_to(st_pos) > 2.2:
						_assign_path(cn, st_pos, true)
					cn["state"] = "LM_STATION_WALK"
					cn["task"] = "Walking to staff %s" % st_name
					clip = "Walk_Loop"
					if not (cn["path"] as Array).is_empty():
						_follow_path(cn, dt, 4.4 * spd_scale, save, bay_builder, skycars, clock)
				else:
					cn["state"] = "LM_STATION_WORK"
					if st_run:
						cn["task"] = "Operating %s" % st_name
						clip = "Fixing_Kneeling"
						if spark_m != null:
							spark_m.visible = true
					else:
						var hr_s := str((save.industry_stations.get(assigned_pid, {}) as Dictionary).get("halted_reason", "STANDBY")) if (save != null and save.industry_stations is Dictionary) else "STANDBY"
						cn["task"] = "Inspecting %s (%s)" % [st_name, hr_s]
						clip = "Idle_Loop"
				if rig_node != null and is_instance_valid(rig_node):
					rig_node.visible = not bool(cn.get("frontier_hidden", false))
					rig_node.position = cn["pos"]
					rig_node.rotation.y = float(cn["yaw"])
				_set_resident_clip(cn, clip, dt)
				return

	# LB-4 · Lanternmouth Stage 3 Evening Supper Routine (evaluated BEFORE Skycar commuting, matching First Light Bay!)
	var want_lm_supper := in_lm_res and (not raid_alarm) and save != null and str(cn.get("carry_res", "")).is_empty() and LanternmouthController.harbour_stage(save) >= 3 and is_supper_window(clock, save)
	if want_lm_supper:
		var tw_lm := LanternmouthTerrain.local_to_world(LanternmouthController.HARBOUR_TAVERN_LOCAL)
		var tav_pos_lm := Vector3(tw_lm.x, LanternmouthTerrain.raw_floor_at(tw_lm), tw_lm.z)
		cn["stationed"] = false
		cn["station_piece_id"] = ""
		if pos.distance_to(tav_pos_lm) > 3.2:
			if (cn["path"] as Array).is_empty() or (cn["target_pos"] as Vector3).distance_to(tav_pos_lm) > 2.5:
				_assign_path(cn, tav_pos_lm, true)
			cn["state"] = "SUPPER_WALK"
			cn["task"] = "Walking to Lantern Basin Tavern Supper"
			clip = "Walk_Loop"
			if not (cn["path"] as Array).is_empty() and _follow_path(cn, dt, 4.2 * spd_scale, save, bay_builder, skycars, clock):
				cn["state"] = "SUPPER"
		else:
			cn["state"] = "SUPPER"
			cn["task"] = "Evening Supper at Lantern Basin Tavern"
			if int(cn.get("last_supper_shift", -1)) != int(save.shift_index):
				cn["last_supper_shift"] = int(save.shift_index)
				cn["suppers"] = int(cn.get("suppers", 0)) + 1
			clip = "Idle_Loop"
		if crate_m != null:
			crate_m.visible = false
		if rig_node != null and is_instance_valid(rig_node):
			rig_node.visible = not bool(cn.get("frontier_hidden", false))
			rig_node.position = cn["pos"]
			rig_node.rotation.y = float(cn["yaw"])
		_set_resident_clip(cn, clip, dt)
		return

	# Evening Supper Routine (last 40s of shift when Tavern is built & reachable within 350 m, unless raid alarm or carrying salvage!)
	var want_supper := (not raid_alarm) and (not on_frontier) and str(cn.get("carry_res", "")).is_empty() and is_supper_window(clock, save) and has_reachable_tavern(bay_builder)
	if want_supper:
		var tav := nearest_reachable_tavern(pos, bay_builder)
		if not tav.is_empty():
			var tpos: Vector3 = tav["pos"]
			cn["stationed"] = false
			cn["station_piece_id"] = ""
			if pos.distance_to(tpos) > 3.2:
				if (cn["path"] as Array).is_empty() or (cn["target_pos"] as Vector3).distance_to(tpos) > 2.5:
					_assign_path(cn, tpos)
				cn["state"] = "SUPPER_WALK"
				cn["task"] = "Walking to Tavern Supper"
				clip = "Walk_Loop"
				if not (cn["path"] as Array).is_empty() and _follow_path(cn, dt, 4.2 * spd_scale, save, bay_builder, skycars, clock):
					cn["state"] = "SUPPER"
			else:
				cn["state"] = "SUPPER"
				cn["task"] = "Evening Supper at Tavern"
				if int(cn.get("last_supper_shift", -1)) != int(save.shift_index):
					cn["last_supper_shift"] = int(save.shift_index)
					cn["suppers"] = int(cn.get("suppers", 0)) + 1
				clip = "Idle_Loop"
			if crate_m != null:
				crate_m.visible = false
			var rig_s: Node3D = cn["node"]
			if rig_s != null and is_instance_valid(rig_s):
				rig_s.position = cn["pos"]
				rig_s.rotation.y = float(cn["yaw"])
			_set_resident_clip(cn, clip, dt)
			return
	elif str(cn.get("state", "")) in ["SUPPER_WALK", "SUPPER"]:
		cn["state"] = "IDLE"
		cn["path"] = []
		cn["path_idx"] = 0

	# Morning Home->Work commute (first MORNING_WALK_S after shift rollover when an accessible bunk exists -> walk via home bunk before work!)
	var elapsed_shift := clock - (float(save.shift_next_clock) - SHIFT_SECONDS) if save != null else 999.0
	if (not raid_alarm) and (not on_frontier) and save != null and int(save.shift_index) > 0 and elapsed_shift >= 0.0 and elapsed_shift <= MORNING_WALK_S and int(cn.get("last_home_shift", -1)) != int(save.shift_index) and str(cn.get("carry_res", "")).is_empty():
		var bunk_list: Array = _cached_bed_survey.get("bunk_positions", [])
		var home_pos := Vector3.ZERO
		var home_lbl := ""
		for bp in bunk_list:
			if bool(bp.get("accessible", false)) and (str(bp.get("kit_id", "")) == "crew_bunkhouse" or home_lbl.is_empty()):
				home_pos = bp["pos"]
				home_lbl = str(bp["name"])
				if str(bp.get("kit_id", "")) == "crew_bunkhouse":
					break
		if not home_lbl.is_empty():
			if pos.distance_to(home_pos) > 3.2:
				if (cn["path"] as Array).is_empty() or (cn["target_pos"] as Vector3).distance_to(home_pos) > 2.5:
					_assign_path(cn, home_pos)
				cn["state"] = "HOME_WALK"
				cn["task"] = "Returning to %s" % home_lbl
				clip = "Walk_Loop"
				if not (cn["path"] as Array).is_empty() and _follow_path(cn, dt, 4.4 * spd_scale, save, bay_builder, skycars, clock):
					cn["last_home_shift"] = int(save.shift_index)
					cn["state"] = "IDLE"
					cn["task"] = "Starting morning shift from %s" % home_lbl
			else:
				cn["last_home_shift"] = int(save.shift_index)
				cn["state"] = "IDLE"
				cn["task"] = "Leaving %s for shift" % home_lbl
			if crate_m != null:
				crate_m.visible = false
			var rig_h: Node3D = cn["node"]
			if rig_h != null and is_instance_valid(rig_h):
				rig_h.position = cn["pos"]
				rig_h.rotation.y = float(cn["yaw"])
			_set_resident_clip(cn, clip, dt)
			return
		elif str(cn.get("state", "")) == "HOME_WALK":
			cn["state"] = "IDLE"
			cn["path"] = []
			cn["path_idx"] = 0
	elif str(cn.get("state", "")) == "HOME_WALK":
		cn["state"] = "IDLE"
		cn["path"] = []
		cn["path_idx"] = 0

	# Sprint MA-5 · Multi-modal Skycar Commute Routine: when an open Passenger Skycar connects wharf & terrace/remote housing,
	# available commuters ride back and forth between home bunks, workplaces & Tavern/Market in real simulated time!
	var mech_busy := (not on_frontier) and (job == "mechanic" and _mechanic_has_work(bay_builder))
	var rig_busy := false
	if (not on_frontier) and job == "rigging" and bay_builder != null:
		for rtag in ["crane", "winch", "lift"]:
			for rrec in bay_builder.pieces_with_tag(rtag):
				var rp_b: Vector3 = rrec["pos"]
				if Vector2(rp_b.x, rp_b.z).length() < 4000.0:
					rig_busy = true
					break
			if rig_busy:
				break
	var open_ln := {}
	var local_raid_alarm := raid_alarm and not on_frontier
	if (not local_raid_alarm) and (not mech_busy) and (not rig_busy) and skycars != null and save != null and str(cn.get("carry_res", "")).is_empty() and not (save.skycar_lines as Array).is_empty():
		for l_raw in save.skycar_lines:
			if l_raw is Dictionary and bool((l_raw as Dictionary).get("commissioned", false)) and bool((l_raw as Dictionary).get("service_open", false)):
				var chk_ra: Dictionary = bay_builder.find_piece(str((l_raw as Dictionary).get("station_a_pid", ""))) if bay_builder != null else {}
				if not chk_ra.is_empty():
					var cra_p: Vector3 = chk_ra["pos"] as Vector3
					var in_lm_comm := LanternmouthTerrain.is_in_bounds(pos, 40.0) and LanternmouthTerrain.is_in_bounds(cra_p, 40.0)
					if cra_p.distance_to(pos) <= 450.0 or in_lm_comm:
						open_ln = l_raw as Dictionary
						break
	var lm_charter_turn := in_lm_res and save != null and LanternmouthController.is_charter_realized(save) and (int(cn.get("commute_leg", 0)) % 3 == 2) and float(cn.get("charter_duty_left", 0.0)) > 0.0
	var can_commute := (not lm_charter_turn) and (not open_ln.is_empty()) and (
		is_pioneer
		or job == "gunner"
		or bool(cn.get("commute_active", false))
		or (job == "rigging" and not bool(cn.get("stationed", false)))
		or (job == "mechanic" and str(cn.get("state", "")) == "IDLE")
	)
	if can_commute:
		var ra_sc: Dictionary = bay_builder.find_piece(str(open_ln.get("platform_a_pid", open_ln.get("station_a_pid", "")))) if bay_builder != null else {}
		var rb_sc: Dictionary = bay_builder.find_piece(str(open_ln.get("platform_b_pid", open_ln.get("station_b_pid", "")))) if bay_builder != null else {}
		if not ra_sc.is_empty() and not rb_sc.is_empty():
			var dest_a: Vector3 = ra_sc["pos"] as Vector3
			var dest_b: Vector3 = rb_sc["pos"] as Vector3
			# Prefer real authored buildings near each terminal (Bunkhouse, Tavern, Market) when reachable!
			for b_tag in ["tavern", "market", "workbench", "bunkhouse"]:
				for brec in (bay_builder.pieces_with_tag(b_tag) if bay_builder != null else []):
					var bp_v: Vector3 = brec["pos"]
					if bp_v.distance_to(dest_b) <= 24.0:
						dest_b = bp_v
						break
					elif bp_v.distance_to(dest_a) <= 24.0:
						dest_a = bp_v
						break
			var leg := int(cn.get("commute_leg", 0))
			var goal_c := dest_b if (leg % 2 == 0) else dest_a
			var wait_c := float(cn.get("commute_wait", 0.0))
			cn["commute_active"] = true
			cn["stationed"] = false
			cn["station_piece_id"] = ""
			if wait_c > 0.0:
				cn["commute_wait"] = maxf(0.0, wait_c - dt)
				cn["state"] = "SKYCAR_COMMUTE"
				var up_lbl := "Lanternmouth Ridge" if in_lm_res else ("Frontier Crown" if on_frontier else "Upper Terrace")
				var lo_lbl := "Lanternmouth Basin" if in_lm_res else ("Frontier Wharf" if on_frontier else "First Light Wharf")
				cn["task"] = "At %s between Skycar shifts" % (up_lbl if leg % 2 == 1 else lo_lbl)
				clip = "Idle_Loop"
			else:
				if pos.distance_to(goal_c) > 3.2:
					if (cn["path"] as Array).is_empty() or (cn["target_pos"] as Vector3).distance_to(goal_c) > 3.0:
						_assign_path(cn, goal_c, true)
					cn["state"] = "SKYCAR_COMMUTE"
					cn["task"] = "Commuting via %s" % str(open_ln.get("name", "Skycar"))
					clip = "Walk_Loop"
					if not (cn["path"] as Array).is_empty():
						if _follow_path(cn, dt, 4.4 * spd_scale, save, bay_builder, skycars, clock):
							var next_leg := leg + 1
							cn["commute_leg"] = next_leg
							cn["commute_wait"] = 2.0
							if in_lm_res and save != null and LanternmouthController.is_charter_realized(save) and (next_leg % 3 == 2):
								cn["charter_duty_left"] = 10.0
							cn["path"] = []
							cn["path_idx"] = 0
				else:
					var next_leg2 := leg + 1
					cn["commute_leg"] = next_leg2
					cn["commute_wait"] = 2.0
					if in_lm_res and save != null and LanternmouthController.is_charter_realized(save) and (next_leg2 % 3 == 2):
						cn["charter_duty_left"] = 10.0
					cn["path"] = []
					cn["path_idx"] = 0
			if str(cn.get("state", "")) == "SKYCAR_WAITING":
				clip = "Idle_Loop"
			if crate_m != null:
				crate_m.visible = false
			var rig_sc: Node3D = cn["node"]
			if rig_sc != null and is_instance_valid(rig_sc):
				rig_sc.visible = not bool(cn.get("frontier_hidden", false))
				rig_sc.position = cn["pos"]
				rig_sc.rotation.y = float(cn["yaw"])
			_set_resident_clip(cn, clip, dt)
			return
	elif bool(cn.get("commute_active", false)) or str(cn.get("state", "")) == "SKYCAR_COMMUTE":
		cn["commute_active"] = false
		cn["state"] = "BLOCKED_CARRY" if not str(cn.get("carry_res", "")).is_empty() else "IDLE"
		cn["path"] = []
		cn["path_idx"] = 0

	# FM-2 + LB-4: Frontier Pioneer crew stay on their Frontier Island (and run living Lanternmouth routines!)
	if on_frontier:
		if crate_m != null:
			crate_m.visible = false
		if in_lm_res and save != null:
			var lm_stg := LanternmouthController.harbour_stage(save)
			var lm_real := LanternmouthController.is_charter_realized(save)
			var lm_cp := LanternmouthController.active_charter_path(save)
			var lm_goal := LanternmouthController.harbour_desk_world_pos()
			var lm_task := "Standing by at Lantern Basin Quay"
			var lm_st := "IDLE"
			if lm_stg >= 3 and is_supper_window(clock, save):
				var tw := LanternmouthTerrain.local_to_world(LanternmouthController.HARBOUR_TAVERN_LOCAL)
				lm_goal = Vector3(tw.x, LanternmouthTerrain.raw_floor_at(tw), tw.z)
				lm_task = "Evening Supper at Lantern Basin Tavern"
				lm_st = "SUPPER"
			elif lm_real:
				var cq_w := LanternmouthTerrain.local_to_world(LanternmouthController.CHARTER_QUAY_LOCAL)
				var cq_pos := Vector3(cq_w.x, LanternmouthTerrain.raw_floor_at(cq_w), cq_w.z)
				var leg_lm := int(floor(clock / 24.0)) % 2
				lm_goal = cq_pos if leg_lm == 0 else LanternmouthController.harbour_desk_world_pos()
				lm_task = "Tending Ochre Ironworks Bins" if lm_cp == "quarry_foundry" else "Mending Cedarstrand Timber & Nets"
				lm_st = "LM_CHARTER_DUTY"
				if float(cn.get("charter_duty_left", 0.0)) > 0.0:
					cn["charter_duty_left"] = maxf(0.0, float(cn["charter_duty_left"]) - dt)
					if float(cn["charter_duty_left"]) <= 0.0:
						cn["commute_leg"] = int(cn.get("commute_leg", 0)) + 1
			if pos.distance_to(lm_goal) > 2.8:
				if (cn["path"] as Array).is_empty() or (cn["target_pos"] as Vector3).distance_to(lm_goal) > 2.4:
					_assign_path(cn, lm_goal, true)
				cn["state"] = lm_st
				cn["task"] = lm_task
				clip = "Walk_Loop"
				if not (cn["path"] as Array).is_empty():
					_follow_path(cn, dt, 4.0 * spd_scale, save, bay_builder, skycars, clock)
			else:
				cn["state"] = lm_st
				cn["task"] = lm_task
				clip = "Idle_Loop"
		else:
			cn["state"] = "IDLE"
			cn["task"] = "Standing by at Frontier Dock"
		var rig_f: Node3D = cn["node"]
		if rig_f != null and is_instance_valid(rig_f):
			rig_f.visible = not bool(cn.get("frontier_hidden", false))
			rig_f.position = cn["pos"]
			rig_f.rotation.y = float(cn["yaw"])
		_set_resident_clip(cn, clip, dt)
		return

	# 1) BEACH SALVAGER: A* walk -> finite pile or Public Tide-Catch Rack -> extract 1 real unit (ZERO dup) -> carry to Depot!
	if job == "salvage":
		var st := str(cn["state"])
		if st == "IDLE":
			cn["unreachable_msg"] = ""
			var pile_pos := FirstLightBay.TIDE_RACK_POS
			var pick_sid := ""
			var found_pile := false
			var best_d := 99999.0
			if bay_node != null and bay_node.get("salvage_nodes") is Array:
				for sn in bay_node.salvage_nodes:
					var sid := "node:" + str(sn["id"])
					var rem_u := int(logistics.source_remaining_units(sid, save)) if (logistics != null and logistics.has_method("source_remaining_units")) else int(sn.get("charges", 0))
					if rem_u <= 0:
						continue
					var sp: Vector3 = sn["world_pos"]
					if nav_graph.is_reachable(pos, sp):
						var d := pos.distance_to(sp)
						if d < best_d:
							best_d = d
							pile_pos = sp
							pick_sid = sid
							found_pile = true
			if not found_pile and save != null and not save.tide_rack_stock.is_empty() and nav_graph.is_reachable(pos, FirstLightBay.TIDE_RACK_POS):
				pile_pos = FirstLightBay.TIDE_RACK_POS
				pick_sid = "node:" + FirstLightBay.TIDE_RACK_ID
				found_pile = true
			if found_pile and _assign_path(cn, pile_pos):
				cn["source_eid"] = pick_sid
				cn["state"] = "WALKING"
				cn["task"] = "Heading to Tide Rack" if pick_sid == "node:" + FirstLightBay.TIDE_RACK_ID else "Heading to Beach Salvage"
			elif save != null and save.tide_rack_stock.is_empty():
				cn["task"] = "Waiting for tide wash-up"
			else:
				cn["unreachable_msg"] = "No walkway to Beach Salvage"
				cn["task"] = "Blocked"
		elif st == "WALKING" or st == "RIDING_LIFT" or (st == "SKYCAR_WAITING" and str(cn.get("carry_res", "")).is_empty()):
			clip = "Idle_Loop" if st in ["RIDING_LIFT", "SKYCAR_WAITING"] else "Walk_Loop"
			if (cn["path"] as Array).is_empty():
				cn["state"] = "IDLE"
			elif _follow_path(cn, dt, 4.4 * spd_scale, save, bay_builder, skycars, clock):
				cn["state"] = "WORKING"
				cn["work_timer"] = 0.0
				cn["task"] = "Gathering Salvage"
		elif st == "WORKING":
			clip = "Fixing_Kneeling"
			cn["work_timer"] = float(cn["work_timer"]) + dt * spd_scale
			if float(cn["work_timer"]) >= 2.4:
				var sid := str(cn.get("source_eid", ""))
				var mat_k := ""
				if logistics != null and logistics.has_method("consume_one_source_unit") and not sid.is_empty():
					mat_k = str(logistics.consume_one_source_unit(sid, save))
				if mat_k.is_empty():
					cn["state"] = "IDLE"
					cn["task"] = "Pile spent — searching"
				else:
					cn["carry_res"] = mat_k
					if save != null and idx < save.residents.size():
						save.residents[idx]["carry_res"] = mat_k
					var dep_q := _nearest_reachable_piece(cn["pos"] as Vector3, bay_builder, ["workbench", "warehouse"])
					var goal_p := FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 16.0)
					var goal_lbl := "First Light Wharf"
					if not (dep_q["rec"] as Dictionary).is_empty():
						goal_p = dep_q["rec"]["pos"]
						goal_lbl = _piece_display_name(dep_q["rec"])
					cn["target_label"] = goal_lbl
					if _assign_path(cn, goal_p):
						cn["unreachable_msg"] = ""
						cn["state"] = "CARRYING"
						cn["task"] = "Carrying %s -> %s" % [mat_k.capitalize(), goal_lbl]
					else:
						# NEVER teleport-deposit when walkway is broken — hold crate in hands until route is restored!
						cn["unreachable_msg"] = "No walkway to %s (holding %s)" % [goal_lbl, mat_k.capitalize()]
						cn["state"] = "BLOCKED_CARRY"
						cn["task"] = "Blocked holding %s" % mat_k.capitalize()
		elif st == "BLOCKED_CARRY":
			clip = "Carry_Idle"
			var held_k := str(cn.get("carry_res", ""))
			if held_k.is_empty():
				cn["state"] = "IDLE"
			else:
				var dep_q2 := _nearest_reachable_piece(cn["pos"] as Vector3, bay_builder, ["workbench", "warehouse"])
				var goal_p2 := FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 16.0)
				var goal_lbl2 := "First Light Wharf"
				if not (dep_q2["rec"] as Dictionary).is_empty():
					goal_p2 = dep_q2["rec"]["pos"]
					goal_lbl2 = _piece_display_name(dep_q2["rec"])
				cn["target_label"] = goal_lbl2
				if _assign_path(cn, goal_p2):
					cn["unreachable_msg"] = ""
					cn["state"] = "CARRYING"
					cn["task"] = "Carrying %s -> %s" % [held_k.capitalize(), goal_lbl2]
				else:
					cn["unreachable_msg"] = "No walkway to %s (holding %s)" % [goal_lbl2, held_k.capitalize()]
					cn["task"] = "Blocked holding %s" % held_k.capitalize()
		elif st == "CARRYING" or (st == "SKYCAR_WAITING" and not str(cn.get("carry_res", "")).is_empty()):
			clip = "Carry_Idle" if st == "SKYCAR_WAITING" else "Carry_Walk"
			if (cn["path"] as Array).is_empty():
				# Nav graph rebuilt mid-carry: re-validate route cleanly instead of teleport-depositing!
				cn["state"] = "BLOCKED_CARRY"
			elif _follow_path(cn, dt, 3.8 * spd_scale, save, bay_builder, skycars, clock):
				cn["state"] = "DELIVERING"
		elif st == "DELIVERING":
			clip = "Carry_Idle"
			var mat_k := str(cn.get("carry_res", "driftwood"))
			if save != null:
				save.resources[mat_k] = mini(99999, int(save.resources.get(mat_k, 0)) + 1)
				if idx < save.residents.size():
					save.residents[idx].erase("carry_res")
				if logistics != null and logistics.has_method("sync_stockpiles"):
					logistics.sync_stockpiles(save)
			cn["deliveries"] = int(cn.get("deliveries", 0)) + 1
			last_job_msg = "%s carried +1 %s to %s." % [str(cn["name"]), mat_k.capitalize(), str(cn.get("target_label", "Depot"))]
			cn["carry_res"] = ""
			cn["state"] = "IDLE"
			cn["task"] = "Delivered %s" % mat_k.capitalize()

	# 2) SHIPWRIGHT MECHANIC: A* walk to damaged piece OR ready staged site -> kneel & mend/assemble!
	elif job == "mechanic":
		var dmg_rec := {}
		var dmg_max := 120
		var ready_site := {}
		if bay_builder != null:
			for p in bay_builder.placed:
				var pp_m: Vector3 = p.get("pos", Vector3.ZERO) as Vector3
				if Vector2(pp_m.x, pp_m.z).length() >= 4000.0:
					continue
				if str(p.get("state", "complete")) == "staged":
					if ready_site.is_empty() and bay_builder.site_materials_ready(p):
						ready_site = p
					continue
				var kp: Resource = KitCatalog.get_piece(str(p["kit_id"]))
				var mhp: int = int(kp.max_hp) if kp != null else 120
				if int(p.get("hp", mhp)) < mhp:
					dmg_rec = p
					dmg_max = mhp
					break
		if not dmg_rec.is_empty():
			var dpid := str(dmg_rec["id"])
			var dname := _piece_display_name(dmg_rec)
			var dpos: Vector3 = dmg_rec["pos"]
			var need_dmg_path := (str(cn.get("target_piece_id", "")) != dpid) or (pos.distance_to(dpos) > 2.6 and (str(cn["state"]) == "IDLE" or (cn["path"] as Array).is_empty()))
			if need_dmg_path:
				if _assign_path(cn, dpos):
					cn["target_piece_id"] = dpid
					cn["target_label"] = dname
					cn["unreachable_msg"] = ""
					cn["state"] = "WALKING"
					cn["task"] = "Heading to mend %s" % dname
				else:
					cn["unreachable_msg"] = "No walkway to %s" % dname
					cn["task"] = "Blocked"
					cn["state"] = "IDLE"
			if str(cn["state"]) in ["WALKING", "RIDING_LIFT", "SKYCAR_WAITING"]:
				clip = "Idle_Loop" if str(cn["state"]) in ["RIDING_LIFT", "SKYCAR_WAITING"] else "Walk_Loop"
				if not (cn["path"] as Array).is_empty() and _follow_path(cn, dt, 4.8 * spd_scale, save, bay_builder, skycars, clock):
					cn["state"] = "WORKING"
					cn["work_timer"] = 0.0
					cn["task"] = "Mending %s" % dname
			elif str(cn["state"]) == "WORKING":
				clip = "Fixing_Kneeling"
				if spark_m != null:
					spark_m.visible = (int(clock * 8.0) % 2 == 0)
				cn["work_timer"] = float(cn["work_timer"]) + dt * spd_scale
				if float(cn["work_timer"]) >= 2.5:
					cn["work_timer"] = 0.0
					dmg_rec["hp"] = mini(dmg_max, int(dmg_rec.get("hp", 50)) + 10)
					if save != null:
						bay_builder.sync_to_save(save)
					if raids != null and raids.has_method("sync_damage_visuals"):
						raids.sync_damage_visuals(bay_builder)
					cn["repairs"] = int(cn.get("repairs", 0)) + 1
					last_job_msg = "%s mended %s (%d/%d HP)." % [str(cn["name"]), dname, int(dmg_rec["hp"]), dmg_max]
					if int(dmg_rec["hp"]) >= dmg_max:
						cn["target_piece_id"] = ""
						cn["state"] = "IDLE"
		elif not ready_site.is_empty():
			var spid := str(ready_site["id"])
			var sname := _piece_display_name(ready_site)
			var spos: Vector3 = ready_site["pos"]
			var need_site_path := (str(cn.get("target_piece_id", "")) != spid) or (pos.distance_to(spos) > 2.6 and (str(cn["state"]) == "IDLE" or (cn["path"] as Array).is_empty()))
			if need_site_path:
				if _assign_path(cn, spos):
					cn["target_piece_id"] = spid
					cn["target_label"] = sname
					cn["unreachable_msg"] = ""
					cn["state"] = "WALKING"
					cn["task"] = "Heading to assemble %s" % sname
				else:
					cn["unreachable_msg"] = "No walkway to %s site" % sname
					cn["task"] = "Blocked"
					cn["state"] = "IDLE"
			if str(cn["state"]) in ["WALKING", "RIDING_LIFT", "SKYCAR_WAITING"]:
				clip = "Idle_Loop" if str(cn["state"]) in ["RIDING_LIFT", "SKYCAR_WAITING"] else "Walk_Loop"
				if not (cn["path"] as Array).is_empty() and _follow_path(cn, dt, 4.6 * spd_scale, save, bay_builder, skycars, clock):
					cn["state"] = "WORKING"
					cn["work_timer"] = 0.0
					cn["task"] = "Assembling %s" % sname
			elif str(cn["state"]) == "WORKING":
				clip = "Fixing_Kneeling"
				if spark_m != null:
					spark_m.visible = (int(clock * 8.0) % 2 == 0)
				cn["work_timer"] = float(cn["work_timer"]) + dt * spd_scale
				if float(cn["work_timer"]) >= 2.2:
					cn["work_timer"] = 0.0
					if logistics != null and float(ready_site.get("assembly_progress", 0.0)) + 0.5 >= 1.0:
						logistics.reclaim_piece_cargo(spid, save)
						logistics.remove_links_for_piece(spid, save, false)
					var a_res: Dictionary = bay_builder.assemble_site(spid, save, 0.5)
					if bool(a_res.get("completed", false)):
						if _npr != null and a_res.get("node") != null:
							_npr.convert_subtree(a_res.get("node"))
						if logistics != null:
							logistics.refresh_endpoints(bay_node, bay_builder, null, save)
						site_just_assembled = true
						last_job_msg = "%s finished assembling %s!" % [str(cn["name"]), sname]
						cn["target_piece_id"] = ""
						cn["state"] = "IDLE"
		else:
			cn["target_piece_id"] = ""
			var wb_q := _nearest_reachable_piece(pos, bay_builder, ["workbench", "hangar"])
			if not (wb_q["rec"] as Dictionary).is_empty():
				cn["unreachable_msg"] = ""
				var wp: Vector3 = wb_q["rec"]["pos"]
				if pos.distance_to(wp) > 2.4:
					if (cn["path"] as Array).is_empty():
						_assign_path(cn, wp)
					cn["state"] = "WALKING"
					cn["task"] = "Returning to %s" % _piece_display_name(wb_q["rec"])
					clip = "Walk_Loop"
					if _follow_path(cn, dt, 4.0 * spd_scale, save, bay_builder, skycars, clock):
						cn["state"] = "WORKING"
				else:
					cn["state"] = "WORKING"
					cn["task"] = "Tending %s" % _piece_display_name(wb_q["rec"])
					clip = "Fixing_Kneeling"
			elif not (wb_q["any"] as Dictionary).is_empty():
				cn["unreachable_msg"] = "No walkway to %s" % _piece_display_name(wb_q["any"])
				cn["task"] = "Blocked"
				cn["state"] = "IDLE"
			else:
				cn["unreachable_msg"] = ""
				cn["task"] = "On Wharf Standby"
				clip = "Idle_Loop"

	# 3) RIGGING & CRANE HAND (e.g. Maren): Must have a live walkable path from the Wharf!
	# Breaking the walkway drops her station boost immediately & logs person_memory so she remembers the repair!
	elif job == "rigging":
		var rq := _nearest_reachable_piece(pos, bay_builder, ["crane", "winch", "lift", "rig_node"], ["skycar_drive_station", "skycar_anchor_tower"])
		var rec_r: Dictionary = rq.get("rec", {})
		var wharf_connected := false
		if not rec_r.is_empty() and nav_graph != null:
			wharf_connected = nav_graph.is_reachable(WHARF_HOME_ANCHOR, rec_r["pos"] as Vector3)
		var cid := str(cn["id"])
		if not rec_r.is_empty() and wharf_connected:
			var rpos: Vector3 = rec_r["pos"]
			var rpid := str(rec_r["id"])
			var rlbl := _piece_display_name(rec_r)
			cn["unreachable_msg"] = ""
			if pos.distance_to(rpos) > 2.5:
				if (cn["path"] as Array).is_empty() or (cn["target_pos"] as Vector3).distance_to(rpos) > 1.5:
					_assign_path(cn, rpos)
				cn["state"] = "WALKING"
				cn["stationed"] = false
				cn["station_piece_id"] = ""
				cn["task"] = "Walking to %s" % rlbl
				clip = "Walk_Loop"
				if _follow_path(cn, dt, 4.4 * spd_scale, save, bay_builder, skycars, clock):
					cn["state"] = "WORKING"
					cn["stationed"] = true
					cn["station_piece_id"] = rpid
			else:
				cn["state"] = "WORKING"
				cn["stationed"] = true
				cn["station_piece_id"] = rpid
				cn["task"] = ("Manning %s (+25%% short shift)" if is_short else "Manning %s (+45%%)") % rlbl
				clip = "Idle_Loop"
			if bool(cn["stationed"]) and save != null:
				var mem: Dictionary = save.person_memory.get(cid, {})
				if bool(mem.get("walkway_broken", false)):
					mem["walkway_broken"] = false
					mem["walkway_repaired"] = true
					mem["repaired_station"] = rlbl
					save.person_memory[cid] = mem
					last_job_msg = "%s: \"Solid planks under my boots again — %s back at full speed.\"" % [str(cn["name"]), rlbl]
		elif not (rq.get("any", {}) as Dictionary).is_empty():
			var any_lbl := _piece_display_name(rq["any"] as Dictionary)
			cn["unreachable_msg"] = "Walkway to %s broken — rebuild path to restore %s" % [any_lbl, str(cn["name"])]
			cn["stationed"] = false
			cn["station_piece_id"] = ""
			cn["task"] = "Blocked (walkway broken)"
			cn["state"] = "IDLE"
			clip = "Idle_Loop"
			# If stranded on the isolated outer dock when its walkway broke, pull back onto the main Wharf apron
			# so she waits safely on land and physically walks back across once the walkway is repaired!
			if nav_graph != null and not nav_graph.is_reachable(WHARF_HOME_ANCHOR, pos):
				cn["pos"] = WHARF_HOME_ANCHOR
				cn["path"] = []
				cn["path_idx"] = 0
			if save != null:
				var mem2: Dictionary = save.person_memory.get(cid, {})
				if not bool(mem2.get("walkway_broken", false)):
					mem2["walkway_broken"] = true
					mem2["broken_station"] = any_lbl
					save.person_memory[cid] = mem2
					last_job_msg = "%s: \"Can't reach %s — the walkway's out!\"" % [str(cn["name"]), any_lbl]
		else:
			cn["unreachable_msg"] = ""
			cn["stationed"] = false
			cn["station_piece_id"] = ""
			cn["task"] = "Wharf Rigging Patrol"
			_patrol_wharf(cn, idx, dt, 3.2)
			clip = "Walk_Loop"

	# 4) TURRET & LOOKOUT GUNNER: Sprints along A* to Flak Turret on Corsair raid alarm; warns if turret disconnected!
	elif job == "gunner":
		var alarm: bool = (raids != null and str(raids.state) in ["warning", "raid"] and str(raids.target_frontier_cid).is_empty())
		var tq := _nearest_reachable_piece(pos, bay_builder, ["turret", "lookout"])
		var has_turret := false
		if bay_builder != null:
			for tr_i in bay_builder.pieces_with_tag("turret"):
				var tr_p: Vector3 = tr_i["pos"] as Vector3
				if Vector2(tr_p.x, tr_p.z).length() < 4000.0:
					has_turret = true
					break
		var tur_only := _nearest_reachable_piece(pos, bay_builder, ["turret"]) if has_turret else {}
		if has_turret and (tur_only["rec"] as Dictionary).is_empty():
			cn["unreachable_msg"] = "No walkway to %s" % _piece_display_name(tur_only["any"])
			cn["stationed"] = false
			cn["task"] = "Blocked"
			cn["state"] = "IDLE"
			clip = "Idle_Loop"
		else:
			cn["unreachable_msg"] = ""
			var use_q := tur_only if (has_turret and not (tur_only["rec"] as Dictionary).is_empty()) else tq
			if alarm and not (use_q["rec"] as Dictionary).is_empty():
				var tpos: Vector3 = use_q["rec"]["pos"]
				var tlbl := _piece_display_name(use_q["rec"])
				if pos.distance_to(tpos) > 2.4:
					if (cn["path"] as Array).is_empty() or (cn["target_pos"] as Vector3).distance_to(tpos) > 1.5:
						_assign_path(cn, tpos)
					cn["state"] = "WALKING"
					cn["stationed"] = false
					cn["task"] = "Sprinting to %s!" % tlbl
					clip = "Sprint_Loop"
					if _follow_path(cn, dt, 6.6, save, bay_builder, skycars, clock):
						cn["state"] = "WORKING"
						cn["stationed"] = true
						cn["task"] = "Manning %s" % tlbl
				else:
					cn["state"] = "WORKING"
					cn["stationed"] = true
					cn["task"] = "Manning %s" % tlbl
					clip = "Idle_Loop"
			else:
				cn["stationed"] = false
				cn["task"] = "Lookout Patrol"
				_patrol_wharf(cn, idx, dt, 3.0 * spd_scale)
				clip = "Walk_Loop"

	if crate_m != null:
		crate_m.visible = (str(cn["state"]) in ["CARRYING", "DELIVERING", "BLOCKED_CARRY"]) or (str(cn["state"]) == "SKYCAR_WAITING" and not str(cn.get("carry_res", "")).is_empty())
	var rig: Node3D = cn["node"]
	if rig != null and is_instance_valid(rig):
		rig.position = cn["pos"]
		rig.rotation.y = float(cn["yaw"])
	_set_resident_clip(cn, clip, dt)

func _patrol_wharf(cn: Dictionary, idx: int, dt: float, spd: float) -> void:
	var pts := [
		FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 12.0),
		FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 44.0),
		FirstLightBay.CENTER + Vector3(-4.0, FirstLightBay.DECK_Y, 10.0),
	]
	if (cn["path"] as Array).is_empty() or int(cn["path_idx"]) >= (cn["path"] as Array).size():
		var next_i := (int(cn.get("patrol_idx", idx)) + 1) % pts.size()
		cn["patrol_idx"] = next_i
		_assign_path(cn, pts[next_i], false)
	_follow_path(cn, dt, spd)

func execute_trade(trade_id: String, save, bay_builder = null, live_clock := -1.0) -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	if visitor_state != "docked":
		return {"ok": false, "reason": "Wait for Visiting Seaplane to dock"}
	for t in active_trades(bay_builder):
		if str(t["id"]) == trade_id:
			var ins: Dictionary = t["inputs"]
			for k in ins:
				if int(save.resources.get(k, 0)) < int(ins[k]):
					return {"ok": false, "reason": "Need %d %s" % [int(ins[k]), str(k).capitalize()]}
			for k in ins:
				save.resources[k] = int(save.resources[k]) - int(ins[k])
			var earn := int(t["scrip"])
			save.scrip += earn
			save.trade_income += earn
			var rcpt_clock := live_clock if live_clock >= 0.0 else float(save.clock)
			save.record_receipt("first_light", current_captain_name(), ins, earn, rcpt_clock)
			visitor_trades_done += 1
			var cap_nm := current_captain_name()
			var extra := ""
			if visitor_trades_done >= VISITOR_HOLD_TRADES:
				visitor_state = "departing"
				visitor_progress = 0.0
				extra = " Hold full — casting off for next captain!"
			return {"ok": true, "scrip": earn, "msg": "Traded with %s: +%d scrip (%d/%d hold).%s" % [cap_nm, earn, visitor_trades_done, VISITOR_HOLD_TRADES, extra]}
	return {"ok": false, "reason": "Unknown trade"}

func buy_blueprint(bp_id: String, save) -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	for b in BLUEPRINTS:
		if str(b["id"]) != bp_id:
			continue
		var unlocks: Array = b["unlocks"]
		var all_owned := true
		for uid in unlocks:
			if not str(uid) in save.unlocked_blueprints:
				all_owned = false
		if all_owned:
			return {"ok": false, "reason": "Already unlocked"}
		var cost := int(b["cost_scrip"])
		if int(save.scrip) < cost:
			return {"ok": false, "reason": "Need %d scrip (trade goods [1-3] first)" % cost}
		save.scrip -= cost
		for uid in unlocks:
			if not str(uid) in save.unlocked_blueprints:
				save.unlocked_blueprints.append(str(uid))
		return {"ok": true, "msg": "Unlocked %s!" % str(b["label"])}
	return {"ok": false, "reason": "Unknown blueprint"}

func next_available_recruit(save) -> Dictionary:
	if save == null:
		return RECRUIT_POOL[0]
	for cand in RECRUIT_POOL:
		var taken := false
		for owned in save.residents:
			if str(owned["id"]) == str(cand["id"]):
				taken = true
		if not taken:
			return cand
	return {}

func hire_next_resident(save, bay_builder) -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	var cap := max_berths(bay_builder)
	if save.residents.size() >= cap:
		return {"ok": false, "reason": "Full berths (%d/%d) — build Crew Bunkhouse!" % [save.residents.size(), cap]}
	var cand := next_available_recruit(save)
	if cand.is_empty():
		return {"ok": false, "reason": "All harbour specialists hired!"}
	var cost := int(cand["cost_scrip"])
	if int(save.scrip) < cost:
		return {"ok": false, "reason": "Need %d scrip to hire %s" % [cost, str(cand["name"])]}
	save.scrip -= cost
	save.residents.append({"id": str(cand["id"]), "name": str(cand["name"]), "role": str(cand["role"]), "job": str(cand.get("job", default_job_for(str(cand["id"]))))})
	sync_residents(save, bay_builder)
	return {"ok": true, "msg": "Hired %s (%s)!" % [str(cand["name"]), str(cand["bonus"])]}

func current_captain_name() -> String:
	var c: Dictionary = VISITORS[visitor_idx % VISITORS.size()]
	return "%s (%s)" % [str(c["name"]), str(c["origin"])]

func near_visitor_or_desk(foot_pos: Vector3, bay_builder) -> bool:
	if visitor_state == "docked":
		if Vector2(foot_pos.x - visitor_dock_target.x, foot_pos.z - visitor_dock_target.z).length() <= 18.0:
			return true
		if Vector2(foot_pos.x - (FirstLightBay.CENTER.x - 1.5), foot_pos.z - (FirstLightBay.CENTER.z + 9.5)).length() <= 14.0:
			return true
	if bay_builder != null:
		for tag in ["fuel", "tavern", "market"]:
			for rec in bay_builder.pieces_with_tag(tag):
				var p: Vector3 = rec["pos"]
				if absf(p.y - foot_pos.y) <= 2.6 and Vector2(p.x - foot_pos.x, p.z - foot_pos.z).length() <= 5.2:
					return true
	return false

static func clear_static_caches() -> void:
	_aviator_tmpl = null
	_aviator_checked = false
