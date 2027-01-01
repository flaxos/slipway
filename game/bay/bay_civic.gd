extends Node3D
## Living Archipelago · Sprint 09 · The last ferry before the mist (Phase IV).
## Owns:
##   - Branching evening crossing chapter (`last_ferry_mist`):
##       Branch A (`evening_berth`): reserve regular berth + rested pilot for 3 honoured evening rotations
##                                   -> daily line of lit passenger windows & scheduled evening flights
##       Branch B (`lee_interchange`): deliver materials (4 Planks, 2 Fittings, 2 Rope) to build sheltered
##                                     Lee-Side Barge & Lift Interchange -> sheltered crossing market,
##                                     freeing the evening plane & running even through exposed squalls
##   - Permanent Company Timetable & Harbour Festival Arrival (readable from ordinary airborne flight!)
##   - Consent-checked Neighbourhood Growth Plots with occupancy/route checks, visible build intervals,
##     safe authored alternates when occupied, and postpone without penalty
##   - 2-Missed-Shift Reversal: visible Harbour Queue Board + quieting 1 operational machine while
##     preserving lit settled houses & earned harbour titles, automatically reopening on restored shift
##   - Recurring Funded Service Challenges, Fresh Post-Festival Ambitions & Frontier Gate readiness

const WorldSign = preload("res://game/rendering/world_sign.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const BayArchipelagoGrowth = preload("res://game/bay/bay_archipelago_growth.gd")
const BayFleet = preload("res://game/bay/bay_fleet.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const Palette = preload("res://game/palette.gd")
const SkyClock = preload("res://game/sky_clock.gd")
const Contact = preload("res://game/shore_contact.gd")

const EVENING_ROTATIONS_REQUIRED := 3
const EVENING_CROSSING_SECONDS := 14.0
const EVENING_FARE_SCRIP := 10
const EVENING_FUEL_CASH := 4
const SQUALL_HOLD_THRESHOLD := 0.35

const LEE_COST := {"planks": 4, "fittings": 2, "rope": 2}
const LEE_BUILD_SECONDS := 12.0
const LEE_MARKET_STOCK_SHIFT := 3
const LEE_MARKET_PAY := 18
const LEE_INTERCHANGE_LOCAL := Vector3(13.5, FirstLightBay.DECK_Y, 29.5)
const LEE_INTERCHANGE_POS := FirstLightBay.CENTER + LEE_INTERCHANGE_LOCAL

const QUEUE_BOARD_LOCAL := Vector3(1.48, FirstLightBay.DECK_Y, 50.5)
const QUEUE_BOARD_POS := FirstLightBay.CENTER + QUEUE_BOARD_LOCAL
const SATELLITE_WORKS_LOCAL := Vector3(54.0, 14.5, 92.0)
const SATELLITE_WORKS_POS := FirstLightBay.CENTER + SATELLITE_WORKS_LOCAL

const CIVIC_PLOT_COST := {"planks": 2, "fittings": 1}
const CIVIC_BUILD_SECONDS := 10.0
const CIVIC_PLOT_CLEAR_RADIUS_M := 5.6
const COLLECTIVE_SHIFT_BUDGET := 120
const COLLECTIVE_MAX_BUDGET := 180

const CIVIC_PLOTS := [
	{
		"id": "west_promenade",
		"name": "West Cove Terrace Stall",
		"primary_local": Vector3(-6.5, FirstLightBay.BEACH_Y, 72.5),
		"alternate_local": Vector3(5.5, FirstLightBay.BEACH_Y, 72.5),
		"primary_label": "West Sand Promenade",
		"alternate_label": "East Sand Promenade (Safe Alternate)",
	},
	{
		"id": "south_terrace",
		"name": "Bluff Foot Artisans' Row",
		"primary_local": Vector3(-17.5, FirstLightBay.BEACH_Y, 81.0),
		"alternate_local": Vector3(18.5, FirstLightBay.BEACH_Y, 81.5),
		"primary_label": "Southwest Terrace Foot",
		"alternate_label": "Southeast Switchback Foot (Safe Alternate)",
	},
]

const CHALLENGES := [
	{
		"id": "mist_timber_run",
		"label": "Mist-Front Timber Run (2 Planks + 1 Rope -> +26 scrip Collective)",
		"inputs": {"planks": 2, "rope": 1},
		"reward": 26,
	},
	{
		"id": "galley_provision_crossing",
		"label": "Galley Provision Crossing (1 Fish Basket + 1 Plank -> +22 scrip Collective)",
		"inputs": {"fish_baskets": 1, "planks": 1},
		"reward": 22,
	},
	{
		"id": "caldera_spare_fittings",
		"label": "Caldera Spare Fittings (1 Fitting + 2 Scrap -> +30 scrip Collective)",
		"inputs": {"fittings": 1, "scrap": 2},
		"reward": 30,
	},
]

const AMBITIONS := {
	"satellite_rebuild": {
		"id": "satellite_rebuild",
		"name": "Rebuild Satellite Works by Delivered Material",
		"summary": "From First Light Wharf or East Headland, deliver 3 batches (2 Planks + 1 Scrap each) to rebuild the foundry works.",
		"target": 3,
	},
	"all_layers_staffed": {
		"id": "all_layers_staffed",
		"name": "Serve Every Inhabited Layer Without Missed Relief",
		"summary": "Maintain >= 2 residents, active timetable, >= 2 shifts & 0 missed shifts for a full served shift.",
		"target": 1,
	},
	"compact_owner": {
		"id": "compact_owner",
		"name": "Compact Owner-Operated Yard",
		"summary": "Thrive peacefully (>= 2 shifts, 0 missed) with 1 owned hull & >= 120 lifetime trade scrip.",
		"target": 1,
	},
}

const AMBITION_ORDER := ["satellite_rebuild", "all_layers_staffed", "compact_owner"]

var last_event_msg := ""
var last_radio_speaker := ""
var last_radio_line := ""
var nav_dirty := false

var _npr = null
var _festival_root: Node3D
var _lit_windows_root: Node3D
var _lee_root: Node3D
var _lee_scaffold: Node3D
var _lee_built: Node3D
var _lee_label: Label3D
var _lee_solids: Array[StaticBody3D] = []
var _civic_plots_root: Node3D
var _plot_nodes: Dictionary = {}  ## plot_id -> {stake, scaffold, built, label, solid, root}
var _queue_board_root: Node3D
var _queue_board_label: Label3D
var _queue_slate_labels: Array[Label3D] = []
var _festival_barges: Array[Node3D] = []
var _satellite_beacon_root: Node3D
var _satellite_label: Label3D
var _last_visual_sig := ""

static func ensure_state(save) -> Dictionary:
	if save == null:
		return {}
	if not (save.civic_state is Dictionary) or save.civic_state.is_empty():
		save.civic_state = {
			"evening_pilot_id": "",
			"evening_rotations": 0,
			"evening_duty_left_s": 0.0,
			"evening_last_shift_run": -1,
			"evening_pending_oid": "",
			"last_rotation_clock": -999.0,
			"lit_windows": 0,
			"lee_build_state": "none",
			"lee_build_progress": 0.0,
			"lee_market_stock": 0,
			"timetable_open": false,
			"festival_active": false,
			"festival_clock": 0.0,
			"queue_board_up": false,
			"quieted_piece_id": "",
			"quieted_label": "",
			"recoveries_count": 0,
			"collective_budget": COLLECTIVE_SHIFT_BUDGET,
			"last_shift_restocked": int(save.shift_index),
			"civic_plots": {
				"west_promenade": {"status": "unoffered", "use_alternate": false, "progress": 0.0, "blocked_by": ""},
				"south_terrace": {"status": "unoffered", "use_alternate": false, "progress": 0.0, "blocked_by": ""},
			},
			"post_festival_choice": "",
			"ambition_progress": 0,
			"ambition_complete": false,
			"frontier_unlocked": false,
			"challenges_completed": 0,
			"active_challenge": {},
		}
	var cs: Dictionary = save.civic_state
	if not cs.has("evening_duty_left_s"):
		cs["evening_duty_left_s"] = 0.0
	if not cs.has("evening_last_shift_run"):
		cs["evening_last_shift_run"] = -1
	if not cs.has("evening_pending_oid"):
		cs["evening_pending_oid"] = ""
	if not cs.has("civic_plots") or not (cs["civic_plots"] is Dictionary):
		cs["civic_plots"] = {}
	var cplots: Dictionary = cs["civic_plots"]
	for spec in CIVIC_PLOTS:
		var pid := str(spec["id"])
		if not cplots.has(pid):
			cplots[pid] = {"status": "unoffered", "use_alternate": false, "progress": 0.0, "blocked_by": ""}
	if not cs.has("collective_budget"):
		cs["collective_budget"] = COLLECTIVE_SHIFT_BUDGET
	if not cs.has("active_challenge") or not (cs["active_challenge"] is Dictionary):
		cs["active_challenge"] = {}
	return cs

static func plot_spec_for(plot_id: String) -> Dictionary:
	for sp in CIVIC_PLOTS:
		if str(sp["id"]) == plot_id:
			return sp
	return {}

static func plot_world_pos(plot_id: String, use_alternate := false) -> Vector3:
	var sp := plot_spec_for(plot_id)
	if sp.is_empty():
		return FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 72.0)
	var loc: Vector3 = sp["alternate_local"] if use_alternate else sp["primary_local"]
	return FirstLightBay.CENTER + loc

static func quieted_endpoint_ids(save) -> Dictionary:
	var out: Dictionary = {}
	if save == null or int(save.missed_shifts_streak) < 2:
		return out
	var cs := ensure_state(save)
	var qpid := str(cs.get("quieted_piece_id", ""))
	if not qpid.is_empty():
		out["piece:" + qpid] = true
	return out

static func _pick_quietable_piece(bay_builder) -> Dictionary:
	if bay_builder == null:
		return {}
	for want_kid in ["crane_davit", "cliff_cargo_lift", "brass_slip_winch"]:
		for rec in bay_builder.placed:
			if str(rec.get("state", "complete")) == "complete" and str(rec.get("kit_id", "")) == want_kid:
				return rec
	return {}

static func _piece_label(rec: Dictionary) -> String:
	var kp: Resource = KitCatalog.get_piece(str(rec.get("kit_id", "")))
	if kp != null:
		return str(kp.display_name)
	return str(rec.get("kit_id", "Machine")).replace("_", " ").capitalize()

static func sync_shift_rollover(save, bay_builder, _clock: float) -> String:
	## Called directly on every BayVisitors shift rollover:
	##   1) Restocks Collective bounded shift budget & Lee Market lots + rotates recurring Service Challenge.
	##   2) Enforces 2-missed-shift reversal (Queue Board + quiet 1 machine while preserving lit houses & tier!)
	##      and automatically reopens the quieted machine when a shift is served cleanly!
	if save == null:
		return ""
	var cs := ensure_state(save)
	var sh_i := int(save.shift_index)
	if int(cs.get("last_shift_restocked", -1)) < sh_i:
		cs["last_shift_restocked"] = sh_i
		cs["collective_budget"] = mini(COLLECTIVE_MAX_BUDGET, int(cs.get("collective_budget", 0)) + COLLECTIVE_SHIFT_BUDGET)
		if str(cs.get("lee_build_state", "none")) == "built":
			cs["lee_market_stock"] = LEE_MARKET_STOCK_SHIFT
		if save.tier != "derelict_cove" and save.tier != "fishing_slip":
			var ch_t: Dictionary = CHALLENGES[sh_i % CHALLENGES.size()]
			cs["active_challenge"] = {
				"id": str(ch_t["id"]),
				"label": str(ch_t["label"]),
				"shift_index": sh_i,
				"inputs": (ch_t["inputs"] as Dictionary).duplicate(),
				"reward": int(ch_t["reward"]),
				"done": false,
			}
	var msg := ""
	if int(save.missed_shifts_streak) >= 2:
		var was_q := bool(cs.get("queue_board_up", false))
		var prev_qid := str(cs.get("quieted_piece_id", ""))
		cs["queue_board_up"] = true
		var cur_q := prev_qid
		var valid_q := false
		if not cur_q.is_empty() and bay_builder != null:
			var frec: Dictionary = bay_builder.find_piece(cur_q)
			valid_q = (not frec.is_empty() and str(frec.get("state", "complete")) == "complete")
		if not valid_q:
			var pick := _pick_quietable_piece(bay_builder)
			if not pick.is_empty():
				cs["quieted_piece_id"] = str(pick["id"])
				cs["quieted_label"] = _piece_label(pick)
			else:
				cs["quieted_piece_id"] = ""
				cs["quieted_label"] = "Wharf Winch Queue"
		if (not was_q) or str(cs.get("quieted_piece_id", "")) != prev_qid:
			msg = "Queue board raised (2 missed shifts) — %s quieted until next served shift (lit houses & %s title kept)." % [
				str(cs.get("quieted_label", "Machine")), BayVisitors.tier_label(save.tier),
			]
	else:
		var was_q := bool(cs.get("queue_board_up", false)) or not str(cs.get("quieted_piece_id", "")).is_empty()
		if was_q:
			var prev_lbl := str(cs.get("quieted_label", "Machine"))
			cs["queue_board_up"] = false
			cs["quieted_piece_id"] = ""
			cs["quieted_label"] = ""
			cs["recoveries_count"] = int(cs.get("recoveries_count", 0)) + 1
			msg = "Service restored — Queue Board lowered & %s reopened for full shift!" % prev_lbl
	return msg

static func check_plot_site(plot_id: String, use_alternate: bool, bay_builder, nav_graph = null) -> Dictionary:
	var sp := plot_spec_for(plot_id)
	if sp.is_empty():
		return {"ok": false, "reason": "Unknown civic plot", "blocked_by": "Unknown"}
	var wpos := plot_world_pos(plot_id, use_alternate)
	var lp := wpos - FirstLightBay.CENTER
	if lp.z < 58.5:
		return {"ok": false, "reason": "Plot encroaches on First Light water lane", "blocked_by": "Water Approach"}
	if bay_builder != null:
		for rec in bay_builder.placed:
			var p: Vector3 = rec["pos"]
			if absf(p.y - wpos.y) > 4.2:
				continue
			var d := Vector2(p.x - wpos.x, p.z - wpos.z).length()
			var kp: Resource = KitCatalog.get_piece(str(rec.get("kit_id", "")))
			var fp_clear := CIVIC_PLOT_CLEAR_RADIUS_M
			if kp != null:
				fp_clear = maxf(CIVIC_PLOT_CLEAR_RADIUS_M, 3.2 + maxf(float(kp.footprint.x), float(kp.footprint.z)) * 0.5)
			if d < fp_clear:
				var bname := _piece_label(rec)
				return {
					"ok": false,
					"reason": "%s occupied by your %s (%.1fm away) — choose Safe Alternate [5] or Postpone [6]." % [
						str(sp["alternate_label"] if use_alternate else sp["primary_label"]), bname, d,
					],
					"blocked_by": bname,
				}
	if nav_graph != null and not (nav_graph.nodes as Array).is_empty():
		if not nav_graph.is_reachable(BayVisitors.WHARF_HOME_ANCHOR, wpos):
			return {
				"ok": false,
				"reason": "Foot route from Old Wharf to %s is disconnected — reconnect walkway or postpone." % str(sp["alternate_label"] if use_alternate else sp["primary_label"]),
				"blocked_by": "No Foot Route",
			}
	return {"ok": true, "pos": wpos, "blocked_by": ""}

static func _find_rested_pilot(save, prefer_id := "") -> String:
	if save == null or save.residents.is_empty():
		return ""
	var flying := BayVisitors.active_flight_pilot_ids(save)
	var maint := BayVisitors.active_maint_crew_ids(save)
	var sky_ops := BayVisitors.active_skycar_operator_ids(save)
	var sky_pax := BayVisitors.active_skycar_passenger_ids(save)
	var pioneers := BayVisitors.active_pioneer_crew_ids(save)
	if not prefer_id.is_empty():
		for r in save.residents:
			var rd: Dictionary = r
			if str(rd.get("id", "")) == prefer_id:
				if not flying.has(prefer_id) and not maint.has(prefer_id) and not sky_ops.has(prefer_id) and not sky_pax.has(prefer_id) and not pioneers.has(prefer_id) and not bool(rd.get("short_shift", false)):
					return prefer_id
	for r in save.residents:
		var rd: Dictionary = r
		var rid := str(rd.get("id", ""))
		if rid.is_empty() or flying.has(rid) or maint.has(rid) or sky_ops.has(rid) or sky_pax.has(rid) or pioneers.has(rid) or bool(rd.get("short_shift", false)):
			continue
		return rid
	return ""

static func _resident_name(save, rid: String) -> String:
	if save == null or rid.is_empty():
		return ""
	for r in save.residents:
		if str((r as Dictionary).get("id", "")) == rid:
			return str((r as Dictionary).get("name", rid))
	return rid

static func compare_evening_branches(clock: float) -> Dictionary:
	## Honest single-variable weather comparison between Branch A (exposed evening seaplane berth)
	## and Branch B (sheltered lee-side barge & lift interchange) at `clock`.
	var squall := SkyClock.squall_level(clock) > SQUALL_HOLD_THRESHOLD
	var mist := SkyClock.mist_level(clock) > 0.20
	return {
		"squall_active": squall,
		"mist_active": mist,
		"branch_a_open": not squall,
		"branch_b_open": true,
		"branch_a_status": "WIND HOLD (squall)" if squall else ("Active (mist-lit windows)" if mist else "Active (daily evening flight)"),
		"branch_b_status": "OPEN · Sheltered lee crossing (frees evening plane)",
		"branch_b_wins_in_squall": squall,
	}

static func return_summary_lines(save, bay_builder = null, nav_graph = null) -> Array[String]:
	## HARBOUR.md:128 — At most 3 material changes with cause, location, and useful next action.
	var lines: Array[String] = []
	if save == null:
		return lines
	var cs := ensure_state(save)
	if bool(cs.get("queue_board_up", false)) and int(save.missed_shifts_streak) >= 2:
		lines.append("QUEUE BOARD (Old Wharf): %s quieted after %d missed shifts — stock Tavern fish meals to reopen next shift." % [
			str(cs.get("quieted_label", "Machine")), int(save.missed_shifts_streak),
		])
	var lf: Dictionary = save.chapters.get("last_ferry_mist", {})
	var lfst := str(lf.get("state", "unseen"))
	if float(cs.get("evening_duty_left_s", 0.0)) > 0.0:
		lines.append("EVENING FERRY IN TRANSIT (First Light Berth): %s underway (%.0fs remaining · pilot & berth reserved)." % [
			_resident_name(save, str(cs.get("evening_pilot_id", ""))), ceilf(float(cs.get("evening_duty_left_s", 0.0))),
		])
	elif bool(cs.get("festival_active", false)):
		var pfc := str(cs.get("post_festival_choice", ""))
		if pfc.is_empty():
			lines.append("FESTIVAL HARBOUR (First Light): Timetable open! Pick a Post-Festival Ambition [8] in Timetable [J].")
		else:
			var amb: Dictionary = AMBITIONS.get(pfc, {})
			lines.append("POST-FESTIVAL (%s): Progress %d/%d%s." % [
				str(amb.get("name", pfc)), int(cs.get("ambition_progress", 0)), int(amb.get("target", 1)),
				" [COMPLETE · FRONTIER OPEN]" if bool(cs.get("ambition_complete", false)) else " — deliver at Wharf [9]",
			])
	elif lfst == "active":
		if str(lf.get("method", "")) == "evening_berth":
			lines.append("EVENING CROSSING (Branch A): %d/%d honoured rotations — run next rested shift crossing [1]." % [
				mini(3, int(cs.get("evening_rotations", 0))), EVENING_ROTATIONS_REQUIRED,
			])
		elif str(cs.get("lee_build_state", "none")) == "building":
			lines.append("LEE INTERCHANGE (Branch B): Construction at %d%% on East Lee Cove." % roundi(float(cs.get("lee_build_progress", 0.0)) * 100.0))
	elif lfst == "unseen" and save.tier in ["seaplane_wharf", "trading_port", "sky_harbour"]:
		lines.append("LAST FERRY REQUEST (Tessa · Collective): Reserve evening berth [1], build Lee Interchange [2], or Decline [3].")
	var cplots: Dictionary = cs.get("civic_plots", {})
	for sp in CIVIC_PLOTS:
		if lines.size() >= 3:
			break
		var pid := str(sp["id"])
		var pd: Dictionary = cplots.get(pid, {})
		var st := str(pd.get("status", "unoffered"))
		if st == "offered":
			var chk := check_plot_site(pid, false, bay_builder, nav_graph)
			if bool(chk["ok"]):
				lines.append("CIVIC CONSENT (%s): Approve primary [4], alternate [5], or postpone [6] (2 Planks + 1 Fitting)." % str(sp["name"]))
			else:
				lines.append("CIVIC PLOT BLOCKED (%s): Primary occupied by %s — approve Safe Alternate [5] or Postpone [6]." % [str(sp["name"]), str(chk.get("blocked_by", "structure"))])
		elif st == "building":
			lines.append("CIVIC BUILD (%s): %d%% complete on %s." % [
				str(sp["name"]), roundi(float(pd.get("progress", 0.0)) * 100.0),
				str(sp["alternate_label"] if bool(pd.get("use_alternate", false)) else sp["primary_label"]),
			])
	while lines.size() > 3:
		lines.pop_back()
	return lines

func setup(npr_pipeline) -> void:
	_npr = npr_pipeline
	_build_visual_scaffolding()

func _std(col: Color, rough := 0.80, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m

func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _cyl(parent: Node3D, rt: float, rb: float, h: float, pos: Vector3, mat: Material, sides := 8, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = sides
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _build_visual_scaffolding() -> void:
	var timber := _std(Color("#7a583b"), 0.82)
	var timber_dk := _std(Color("#473424"), 0.88)
	var brass := _std(Palette.BRASS_BRIGHT, 0.34, 0.72)
	var vermilion := _std(Color("#c44a32"), 0.74)
	var glow := _std(Palette.AMBER_GLOW, 0.28, 0.0, 2.3)
	var glow_red := _std(Color("#ff6b3d"), 0.30, 0.0, 2.0)

	# 1. Harbour Festival Root (grounded wharf lantern arches + 2 illuminated festival barges clear of fairway + airborne-readable mast crowns)
	_festival_root = Node3D.new()
	_festival_root.name = "HarbourFestivalVisuals"
	_festival_root.visible = false
	add_child(_festival_root)
	# Plinths sit at x = +/-1.92 solidly on T-Head deck (z=10.0, clear of workbench/fuel dock) & Old Wharf plank pi=0 (z=53.0)
	for az in [10.0, 53.0]:
		var arch_wrap := Node3D.new()
		arch_wrap.name = "FestivalArch_z%d" % int(az)
		arch_wrap.position = FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, az)
		var arch_glb := KitVisuals.build_hero_prop("festival_lantern_arch")
		if arch_glb != null:
			arch_wrap.add_child(arch_glb)
		else:
			for sx in [-1.92, 1.92]:
				_cyl(arch_wrap, 0.20, 0.22, 5.8, Vector3(sx, 2.9, 0.0), timber)
			_box(arch_wrap, Vector3(4.9, 0.36, 0.44), Vector3(0.0, 5.6, 0.0), vermilion)
			for li in 5:
				_box(arch_wrap, Vector3(0.38, 0.48, 0.38), Vector3(-1.36 + float(li) * 0.68, 4.9, 0.0), glow if li % 2 == 0 else glow_red)
		_festival_root.add_child(arch_wrap)
	# Overhead glowing lantern festoon garland linking T-Head Arch to Old Wharf entrance arch (visible from approach!)
	for fi in 7:
		var fz := lerpf(15.5, 47.5, float(fi) / 6.0)
		var fy := FirstLightBay.DECK_Y + 5.6 - sin((float(fi) / 6.0) * PI) * 0.75
		_box(_festival_root, Vector3(0.42, 0.50, 0.42), FirstLightBay.CENTER + Vector3(0.0, fy, fz), glow if fi % 2 == 0 else glow_red)
	# Festival Harbour Title Banner high above Wharf T-Head Arch (clearly readable on airborne final!)
	var flbl := WorldSign.new()
	flbl.text = "FIRST LIGHT HARBOUR FESTIVAL\nTIMETABLE OPEN"
	flbl.font_size = 52
	flbl.pixel_size = 0.015
	flbl.outline_size = 9
	flbl.outline_modulate = Color("#1c120a")
	flbl.modulate = Color("#ffe394")
	flbl.position = FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y + 8.8, 10.0)
	flbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_festival_root.add_child(flbl)

	# Two illuminated Festival Barges moored strictly outside fairway (x=-52, z=-8 and x=+56, z=-18) with tall airborne-readable lantern masts
	_festival_barges.clear()
	for bi in 2:
		var bpos := FirstLightBay.CENTER + (Vector3(-52.0, 0.25, -8.0) if bi == 0 else Vector3(56.0, 0.25, -18.0))
		var bn := Node3D.new()
		bn.name = "FestivalBarge_%d" % bi
		bn.position = bpos
		bn.rotation.y = 0.35 if bi == 0 else -0.42
		var bglb := KitVisuals.build_hero_prop("bulk_buyer_barge")
		if bglb != null:
			bglb.scale = Vector3.ONE * 0.85
			bn.add_child(bglb)
		else:
			_box(bn, Vector3(4.6, 1.5, 11.0), Vector3(0.0, 0.75, 0.0), timber)
		for li in 5:
			var lz := -4.0 + float(li) * 2.0
			_box(bn, Vector3(0.75, 0.84, 0.75), Vector3(0.0, 5.2 + sin(float(li) * 0.8) * 0.42, lz), glow if li % 2 == 0 else glow_red)
		_cyl(bn, 0.12, 0.15, 8.2, Vector3(0.0, 4.1, -4.4), brass)
		_box(bn, Vector3(0.14, 1.35, 3.4), Vector3(0.0, 7.2, -2.8), vermilion)
		_box(bn, Vector3(0.95, 1.05, 0.95), Vector3(0.0, 8.4, -4.4), glow)
		_festival_root.add_child(bn)
		_festival_barges.append(bn)

	# 2. Daily Lit Evening Passenger Windows & Grounded Lantern Stanchions (ZERO floating geometry!)
	_lit_windows_root = Node3D.new()
	_lit_windows_root.name = "EveningPassengerWindows"
	add_child(_lit_windows_root)
	var win_spots := [
		FirstLightBay.CENTER + Vector3(10.70, FirstLightBay.LOOKOUT_Y + 1.85, 93.15),  # West front wall of SwitchbackTerraceCottage (centered between corner post x=10.27 & front door x=11.125!)
		FirstLightBay.CENTER + Vector3(8.2, FirstLightBay.LOOKOUT_Y, 86.2),           # Grounded Cliff Lookout corner beacon post
		FirstLightBay.CENTER + Vector3(24.4, 7.5, 85.6),                              # Grounded Switchback Upper Landing lantern post
		FirstLightBay.CENTER + Vector3(34.2, 4.4, 80.0),                              # Grounded Switchback Lower Landing lantern post
		FirstLightBay.CENTER + Vector3(-1.75, FirstLightBay.DECK_Y, 26.0),            # Grounded Old Wharf west stanchion (inside +/-2.1 deck!)
		FirstLightBay.CENTER + Vector3(1.75, FirstLightBay.DECK_Y, 26.0),             # Grounded Old Wharf east stanchion (inside +/-2.1 deck!)
	]
	for wi in win_spots.size():
		var wn := Node3D.new()
		wn.name = "LitEveningWindow_%d" % wi
		wn.position = win_spots[wi]
		wn.visible = false
		if wi == 0:
			_box(wn, Vector3(0.68, 0.92, 0.24), Vector3.ZERO, glow)
			_box(wn, Vector3(0.78, 0.14, 0.34), Vector3(0.0, 0.50, 0.0), vermilion)
			_box(wn, Vector3(0.74, 0.12, 0.28), Vector3(0.0, -0.50, 0.0), timber_dk)
		else:
			# Grounded timber plinth + post + brass-and-vermilion evening commuter lantern box seated cleanly on deck!
			_box(wn, Vector3(0.42, 0.22, 0.42), Vector3(0.0, 0.11, 0.0), timber_dk)
			_cyl(wn, 0.09, 0.11, 2.55, Vector3(0.0, 1.32, 0.0), timber_dk)
			_box(wn, Vector3(0.68, 0.64, 0.68), Vector3(0.0, 2.75, 0.0), glow)
			_box(wn, Vector3(0.86, 0.14, 0.86), Vector3(0.0, 3.12, 0.0), vermilion)
			_box(wn, Vector3(0.76, 0.10, 0.76), Vector3(0.0, 2.38, 0.0), brass)
		_lit_windows_root.add_child(wn)

	# 3. Branch B · Lee-Side Barge & Lift Interchange Pier on sheltered East Lee Cove (x=+13.5, z=29.5 — clear of z=34.0 lantern!)
	_lee_root = Node3D.new()
	_lee_root.name = "LeeSideInterchangePier"
	_lee_root.position = LEE_INTERCHANGE_POS
	_lee_root.visible = false
	add_child(_lee_root)
	_lee_scaffold = Node3D.new()
	_lee_scaffold.name = "LeeBuildScaffold"
	_lee_scaffold.visible = false
	_lee_root.add_child(_lee_scaffold)
	for sx in [-4.2, 0.0, 4.2]:
		for sz in [-2.6, 2.6]:
			_cyl(_lee_scaffold, 0.14, 0.18, 3.6, Vector3(sx, 0.6, sz), timber_dk)
	_box(_lee_scaffold, Vector3(9.2, 0.18, 5.8), Vector3(0.0, -0.10, 0.0), timber)
	_box(_lee_scaffold, Vector3(7.2, 0.18, 2.6), Vector3(-7.6, -0.10, 0.0), timber)

	_lee_built = Node3D.new()
	_lee_built.name = "LeeBuiltPavilion"
	_lee_built.visible = false
	_lee_root.add_child(_lee_built)
	var lee_glb := KitVisuals.build_hero_prop("lee_interchange_pier")
	if lee_glb != null:
		_lee_built.add_child(lee_glb)
	else:
		_box(_lee_built, Vector3(9.6, 0.32, 6.4), Vector3(0.0, -0.16, 0.0), timber)
	# Walkable timber lee gangway bridging from Old Wharf (x=+2.2) to Lee Pier (x=+8.7)
	_box(_lee_built, Vector3(7.2, 0.24, 2.8), Vector3(-7.7, -0.12, 0.0), timber)
	for gz in [-1.32, 1.32]:
		_box(_lee_built, Vector3(7.0, 0.10, 0.10), Vector3(-7.7, 0.88, gz), timber_dk)
		for gx in [-10.8, -7.7, -4.6]:
			_cyl(_lee_built, 0.06, 0.07, 1.0, Vector3(gx, 0.42, gz), timber_dk)
	# Moored sheltered commuter barge beside OPEN NORTH apron & cargo lift davit of Lee Pier!
	var lbarge := KitVisuals.build_hero_prop("fish_seller_skiff")
	if lbarge != null:
		lbarge.position = Vector3(1.4, -0.92, -4.6)
		lbarge.rotation.y = PI * 0.5
		lbarge.scale = Vector3.ONE * 1.15
		_lee_built.add_child(lbarge)
	_lee_label = WorldSign.new()
	_lee_label.text = "LEE-SIDE INTERCHANGE\nSHELTERED CROSSING MARKET"
	_lee_label.font_size = 34
	_lee_label.pixel_size = 0.0080
	_lee_label.outline_size = 6
	_lee_label.outline_modulate = Color("#141210")
	_lee_label.modulate = Color("#c8f4df")
	_lee_label.position = Vector3(0.0, 5.2, 0.0)
	_lee_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_lee_root.add_child(_lee_label)
	# Full Contact.solid colliders for Pier Pontoon, Gangway, South Market Pavilion & Moored Barge (active only when built!)
	_lee_solids.clear()
	for sspec in [
		[Vector3(9.8, 2.8, 6.6), Vector3(0.0, -1.45, 0.0)],
		[Vector3(7.2, 2.4, 2.8), Vector3(-7.7, -1.25, 0.0)],
		[Vector3(5.8, 3.2, 2.5), Vector3(-0.6, 1.5, 1.4)],
		[Vector3(5.4, 1.6, 2.4), Vector3(1.4, -0.45, -4.6)],
	]:
		var sh := BoxShape3D.new()
		sh.size = sspec[0] as Vector3
		_lee_solids.append(Contact.solid(_lee_root, sh, sspec[1] as Vector3, 0))

	# 4. Consent-Checked Neighbourhood Growth Plots
	_civic_plots_root = Node3D.new()
	_civic_plots_root.name = "CivicGrowthPlots"
	add_child(_civic_plots_root)
	_plot_nodes.clear()
	for sp in CIVIC_PLOTS:
		var pid := str(sp["id"])
		var proot := Node3D.new()
		proot.name = "CivicPlot_" + pid
		proot.position = plot_world_pos(pid, false)
		proot.visible = false
		_civic_plots_root.add_child(proot)
		var stake := Node3D.new()
		stake.name = "SurveyStakes"
		for sx in [-2.6, 2.6]:
			for sz in [-2.2, 2.2]:
				_cyl(stake, 0.07, 0.09, 1.4, Vector3(sx, 0.7, sz), vermilion)
		proot.add_child(stake)
		var scaf := Node3D.new()
		scaf.name = "BuildScaffold"
		scaf.visible = false
		for sx in [-2.6, 2.6]:
			for sz in [-2.2, 2.2]:
				_cyl(scaf, 0.11, 0.13, 3.4, Vector3(sx, 1.7, sz), timber_dk)
		_box(scaf, Vector3(5.6, 0.25, 4.8), Vector3(0.0, 0.18, 0.0), timber)
		_box(scaf, Vector3(5.6, 0.16, 4.8), Vector3(0.0, 3.3, 0.0), timber)
		proot.add_child(scaf)
		var built := Node3D.new()
		built.name = "CivicPavilion"
		built.visible = false
		var pglb := KitVisuals.build_hero_prop("civic_market_pavilion")
		if pglb != null:
			built.add_child(pglb)
		else:
			_box(built, Vector3(5.4, 3.2, 3.6), Vector3(0.0, 1.6, 0.0), timber)
		proot.add_child(built)
		var plbl := WorldSign.new()
		plbl.text = str(sp["name"]).to_upper()
		plbl.font_size = 26
		plbl.pixel_size = 0.0064
		plbl.outline_size = 6
		plbl.outline_modulate = Color("#141210")
		plbl.modulate = Color("#ffe394")
		plbl.position = Vector3(0.0, 5.15, 0.0)
		plbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		proot.add_child(plbl)
		var psh := BoxShape3D.new()
		psh.size = Vector3(5.6, 3.4, 3.8)
		var psolid := Contact.solid(proot, psh, Vector3(0.0, 1.7, 0.5), 0)
		_plot_nodes[pid] = {
			"root": proot,
			"stake": stake,
			"scaffold": scaf,
			"built": built,
			"label": plbl,
			"solid": psolid,
		}

	# 5. Harbour Queue Board (grounded on solid planks z=50..51 over +1.6 stringer, clear of z=46 lantern & z=53 arch, chalk written directly on slate!)
	_queue_board_root = Node3D.new()
	_queue_board_root.name = "HarbourQueueBoard"
	_queue_board_root.position = QUEUE_BOARD_POS
	_queue_board_root.rotation.y = 0.72
	_queue_board_root.visible = false
	add_child(_queue_board_root)
	_cyl(_queue_board_root, 0.09, 0.11, 2.8, Vector3(-0.65, 1.4, 0.0), timber_dk)
	_cyl(_queue_board_root, 0.09, 0.11, 2.8, Vector3(0.65, 1.4, 0.0), timber_dk)
	_box(_queue_board_root, Vector3(2.1, 1.28, 0.14), Vector3(0.0, 2.2, 0.0), vermilion)
	_box(_queue_board_root, Vector3(1.9, 1.08, 0.18), Vector3(0.0, 2.2, 0.0), _std(Color("#1d2326"), 0.85))
	_box(_queue_board_root, Vector3(2.0, 0.09, 0.26), Vector3(0.0, 1.54, 0.0), brass)
	_box(_queue_board_root, Vector3(0.32, 0.36, 0.32), Vector3(0.0, 3.06, 0.0), glow_red)
	_queue_slate_labels.clear()
	for side_s in [1.0, -1.0]:
		var sl := WorldSign.new()
		sl.text = "HARBOUR QUEUE BOARD\n2 MISSED SHIFTS\nSERVE NEXT SHIFT TO REOPEN"
		sl.font_size = 24
		sl.pixel_size = 0.0046
		sl.outline_size = 4
		sl.outline_modulate = Color("#101416")
		sl.modulate = Color("#f6ecd4")
		sl.position = Vector3(0.0, 2.22, 0.105 * side_s)
		sl.rotation.y = 0.0 if side_s > 0.0 else PI
		sl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		_queue_board_root.add_child(sl)
		_queue_slate_labels.append(sl)
	_queue_board_label = _queue_slate_labels[0]

	# 6. Post-Festival Satellite Works Beacon on East Headland Overlook (116 m clear of West Overlook Outpost!)
	_satellite_beacon_root = Node3D.new()
	_satellite_beacon_root.name = "SatelliteWorksRebuild"
	_satellite_beacon_root.position = SATELLITE_WORKS_POS
	_satellite_beacon_root.visible = false
	add_child(_satellite_beacon_root)
	_box(_satellite_beacon_root, Vector3(4.6, 2.8, 3.6), Vector3(0.0, 1.4, 0.0), timber)
	_cyl(_satellite_beacon_root, 0.45, 0.55, 4.8, Vector3(1.4, 3.2, 0.0), brass)
	_box(_satellite_beacon_root, Vector3(1.1, 1.1, 1.1), Vector3(1.4, 5.8, 0.0), glow)
	_satellite_label = WorldSign.new()
	_satellite_label.text = "SATELLITE FOUNDRY WORKS\nREBUILT BY DELIVERY"
	_satellite_label.font_size = 38
	_satellite_label.pixel_size = 0.011
	_satellite_label.modulate = Color("#ffe394")
	_satellite_label.position = Vector3(0.0, 7.6, 0.0)
	_satellite_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_satellite_beacon_root.add_child(_satellite_label)

	if _npr != null:
		_npr.convert_subtree(_festival_root)
		_npr.convert_subtree(_lit_windows_root)
		_npr.convert_subtree(_lee_root)
		_npr.convert_subtree(_civic_plots_root)
		_npr.convert_subtree(_queue_board_root)
		_npr.convert_subtree(_satellite_beacon_root)

func _ensure_lee_walkable_surface(active: bool) -> void:
	## Exact split walkable rectangles: Lee Gangway (z=28.1..30.9) + Lee Pier (z=26.3..32.7) — zero walking on sea air!
	var specs := [
		[2.0, 9.0, 28.1, 30.9, FirstLightBay.DECK_Y, "Lee Interchange Gangway", false],
		[8.7, 18.3, 26.3, 32.7, FirstLightBay.DECK_Y, "Lee Interchange Pier", false],
	]
	if active:
		for sp in specs:
			var nm := str(sp[5])
			var found := false
			for s in FirstLightBay.extra_surfaces:
				if (s as Array).size() > 5 and str((s as Array)[5]) == nm:
					found = true
					break
			if not found:
				FirstLightBay.extra_surfaces.append(sp)
				nav_dirty = true
	else:
		for i in range(FirstLightBay.extra_surfaces.size() - 1, -1, -1):
			var s: Array = FirstLightBay.extra_surfaces[i]
			if s.size() > 5 and str(s[5]) in ["Lee Interchange Gangway", "Lee Interchange Pier"]:
				FirstLightBay.extra_surfaces.remove_at(i)
				nav_dirty = true

func sync_from_save(save, bay_builder = null) -> void:
	if save == null:
		return
	var cs := ensure_state(save)
	var fest := bool(cs.get("festival_active", false))
	if _festival_root != null:
		_festival_root.visible = fest
	var lw := int(cs.get("lit_windows", 0))
	if _lit_windows_root != null:
		for i in _lit_windows_root.get_child_count():
			(_lit_windows_root.get_child(i) as Node3D).visible = (i < lw)
	var lee_st := str(cs.get("lee_build_state", "none"))
	var lee_pr := float(cs.get("lee_build_progress", 0.0))
	if _lee_root != null:
		_lee_root.visible = (lee_st != "none")
		_lee_scaffold.visible = (lee_st == "building")
		_lee_built.visible = (lee_st == "built")
		for ls in _lee_solids:
			if ls != null and is_instance_valid(ls):
				ls.collision_layer = Contact.LAYER if lee_st == "built" else 0
		if _lee_label != null:
			if lee_st == "building":
				_lee_label.text = "BUILDING LEE INTERCHANGE\n%d%% COMPLETE" % roundi(lee_pr * 100.0)
			else:
				_lee_label.text = "LEE-SIDE INTERCHANGE\nSHELTERED MARKET (%d/3 LOTS)" % int(cs.get("lee_market_stock", 0))
	_ensure_lee_walkable_surface(lee_st == "built")

	var cplots: Dictionary = cs.get("civic_plots", {})
	for sp in CIVIC_PLOTS:
		var pid := str(sp["id"])
		if not _plot_nodes.has(pid):
			continue
		var pn: Dictionary = _plot_nodes[pid]
		var pd: Dictionary = cplots.get(pid, {})
		var st := str(pd.get("status", "unoffered"))
		var alt := bool(pd.get("use_alternate", false))
		var pr := float(pd.get("progress", 0.0))
		var proot: Node3D = pn["root"]
		proot.position = plot_world_pos(pid, alt)
		proot.visible = st in ["offered", "building", "built"]
		(pn["stake"] as Node3D).visible = (st == "offered")
		(pn["scaffold"] as Node3D).visible = (st == "building")
		(pn["built"] as Node3D).visible = (st == "built")
		(pn["solid"] as StaticBody3D).collision_layer = Contact.LAYER if st == "built" else 0
		var plbl: Label3D = pn["label"]
		if st == "offered":
			plbl.text = "SURVEYED PLOT · %s\nCONSENT IN TIMETABLE [J]" % str(sp["name"]).to_upper()
		elif st == "building":
			plbl.text = "BUILDING %s · %d%%" % [str(sp["name"]).to_upper(), roundi(pr * 100.0)]
		else:
			plbl.text = "%s\n(%s)" % [str(sp["name"]).to_upper(), "ALT SITE" if alt else "PROMENADE"]

	var q_up := bool(cs.get("queue_board_up", false)) and int(save.missed_shifts_streak) >= 2
	if _queue_board_root != null:
		_queue_board_root.visible = q_up
		if q_up:
			var q_txt_board := "QUEUE BOARD · %d MISSED SHIFTS\nQUIETED: %s\nServe next shift to reopen" % [
				int(save.missed_shifts_streak), str(cs.get("quieted_label", "Machine")),
			]
			for sl in _queue_slate_labels:
				if sl != null and is_instance_valid(sl):
					sl.text = q_txt_board

	if _satellite_beacon_root != null:
		var sat_ok := str(cs.get("post_festival_choice", "")) == "satellite_rebuild" and int(cs.get("ambition_progress", 0)) >= 1
		_satellite_beacon_root.visible = sat_ok
		if sat_ok and _satellite_label != null:
			var prog_s := int(cs.get("ambition_progress", 0))
			_satellite_label.text = "SATELLITE FOUNDRY WORKS\n%s" % ("REBUILT & ACTIVE ✓" if prog_s >= 3 else "DELIVERED %d/3 BATCHES" % prog_s)
	_last_visual_sig = "%s|%d|%s|%d|%s" % [str(fest), lw, lee_st, int(q_up), str(cplots)]

func step(dt: float, clock: float, save, bay_builder, _visitors = null) -> void:
	last_event_msg = ""
	last_radio_speaker = ""
	last_radio_line = ""
	if save == null:
		return
	var cs := ensure_state(save)

	# 1. Organically announce 'The last ferry before the mist' once harbour is a working Seaplane Wharf+ (unless declined!)
	var lf: Dictionary = save.chapters.get("last_ferry_mist", {})
	var lfst := str(lf.get("state", "unseen"))
	if lfst == "unseen" and save.tier in ["seaplane_wharf", "trading_port", "sky_harbour"] and not save.residents.is_empty():
		save.chapters["last_ferry_mist"] = {"state": "active", "method": "", "commissioned_clock": 0.0}
		last_radio_speaker = "tessa"
		last_radio_line = "Tessa (Far Lantern Collective): Mist's rolling in early this week. Open Timetable [J] — reserve an evening berth & rested pilot [1], build a sheltered Lee Interchange [2], or decline [3] if you're hauling heavy."
		last_event_msg = "Chapter opened · The last ferry before the mist — open Timetable [J] (or ignore freely)."
		lfst = "active"

	# 2. Propose surveyed Neighbourhood Growth Plot #1 once served_shifts_streak >= 1 OR festival/evening crossing active (never auto-builds!)
	if lfst != "declined":
		var cplots: Dictionary = cs["civic_plots"]
		var wp: Dictionary = cplots["west_promenade"]
		if str(wp.get("status", "unoffered")) == "unoffered" and (int(save.served_shifts_streak) >= 1 or bool(cs.get("timetable_open", false)) or int(cs.get("evening_rotations", 0)) >= 1):
			wp["status"] = "offered"
			if last_event_msg.is_empty():
				last_event_msg = "Civic Growth Proposal: West Cove Terrace Stall awaits your consent in Timetable [J]!"
		var stp: Dictionary = cplots["south_terrace"]
		if str(stp.get("status", "unoffered")) == "unoffered" and str(wp.get("status", "")) == "built" and bool(cs.get("festival_active", false)):
			stp["status"] = "offered"

	# 2b. Advance active Branch A Evening Ferry timed crossing (pilot & berth genuinely occupied during transit!)
	var ev_duty := float(cs.get("evening_duty_left_s", 0.0))
	if ev_duty > 0.0:
		ev_duty = maxf(0.0, ev_duty - dt)
		cs["evening_duty_left_s"] = ev_duty
		if ev_duty <= 0.0:
			_settle_evening_crossing_arrival(save, bay_builder, clock)

	# 3. Advance visible Lee-Side Interchange construction interval (Branch B)
	if str(cs.get("lee_build_state", "none")) == "building":
		var mech_boost := 1.35 if BayVisitors.count_job(save, "mechanic") >= 1 else 1.0
		var next_p := minf(1.0, float(cs.get("lee_build_progress", 0.0)) + (dt * mech_boost) / LEE_BUILD_SECONDS)
		cs["lee_build_progress"] = next_p
		if next_p >= 1.0:
			cs["lee_build_state"] = "built"
			cs["lee_market_stock"] = LEE_MARKET_STOCK_SHIFT
			cs["lit_windows"] = maxi(int(cs.get("lit_windows", 0)), 2)
			cs["timetable_open"] = true
			if not bool(cs.get("festival_active", false)):
				cs["festival_active"] = true
				cs["festival_clock"] = clock
			save.chapters["last_ferry_mist"] = {
				"state": "complete",
				"method": "lee_interchange",
				"commissioned_clock": clock,
			}
			last_radio_speaker = "tessa"
			last_radio_line = "Lee-Side Interchange is open! Barges & lift are moving sheltered commuters, your evening plane stays free, and the Harbour Festival lanterns are lit!"
			last_event_msg = "★ Branch B Complete: Lee-Side Interchange & Sheltered Crossing Market open + Harbour Festival lit!"

	# 4. Advance visible Civic Plot build intervals
	var cplots2: Dictionary = cs["civic_plots"]
	for sp in CIVIC_PLOTS:
		var pid := str(sp["id"])
		var pd: Dictionary = cplots2[pid]
		if str(pd.get("status", "")) == "building":
			var mech_b2 := 1.30 if BayVisitors.count_job(save, "mechanic") >= 1 else 1.0
			var np2 := minf(1.0, float(pd.get("progress", 0.0)) + (dt * mech_b2) / CIVIC_BUILD_SECONDS)
			pd["progress"] = np2
			if np2 >= 1.0:
				pd["status"] = "built"
				cs["lit_windows"] = mini(6, int(cs.get("lit_windows", 0)) + 1)
				last_event_msg = "Civic Neighbourhood Growth complete: %s opened on %s!" % [
					str(sp["name"]), str(sp["alternate_label"] if bool(pd.get("use_alternate", false)) else sp["primary_label"]),
				]

	# 5. Gentle festival barge sway on water
	if _festival_root != null and _festival_root.visible:
		for bi in _festival_barges.size():
			var bn := _festival_barges[bi]
			if bn != null and is_instance_valid(bn):
				bn.position.y = 0.25 + sin(clock * 1.5 + float(bi) * 1.8) * 0.10
				bn.rotation.z = sin(clock * 1.1 + float(bi)) * 0.03

	sync_from_save(save, bay_builder)

# ── Player Actions (Invoked via TimetablePanel [J]) ──────────────────────────────────────────────────

func decline_evening_crossing(save) -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	var lf: Dictionary = save.chapters.get("last_ferry_mist", {})
	if str(lf.get("state", "unseen")) == "complete":
		return {"ok": false, "reason": "Evening Crossing already commissioned — permanent timetable is active!"}
	var cs := ensure_state(save)
	if float(cs.get("evening_duty_left_s", 0.0)) > 0.0:
		return {"ok": false, "reason": "Evening ferry crossing currently underway — wait for landing before declining."}
	if str(cs.get("lee_build_state", "none")) != "none":
		return {"ok": false, "reason": "Lee-Side Interchange is already underway or commissioned — cannot decline now."}
	cs["evening_pilot_id"] = ""
	save.chapters["last_ferry_mist"] = {"state": "declined", "method": "", "commissioned_clock": 0.0}
	return {"ok": true, "msg": "Declined Tessa's evening crossing request — no penalty, free freight & Sky Harbour remain open."}

func _settle_evening_crossing_arrival(save, bay_builder, clock: float) -> void:
	var cs := ensure_state(save)
	var oid := str(cs.get("evening_pending_oid", ""))
	if oid.is_empty():
		oid = "ev_rot_%d_%s" % [int(save.shift_index), save.alloc_lot_id()]
	cs["evening_duty_left_s"] = 0.0
	cs["evening_pending_oid"] = ""
	if save.completed_ops.has(oid):
		return
	var pilot_id := str(cs.get("evening_pilot_id", ""))
	var bud := int(cs.get("collective_budget", 0))
	var pay := mini(EVENING_FARE_SCRIP, bud)
	cs["collective_budget"] = maxi(0, bud - pay)
	cs["evening_rotations"] = int(cs.get("evening_rotations", 0)) + 1
	cs["last_rotation_clock"] = clock
	cs["lit_windows"] = mini(6, int(cs.get("lit_windows", 0)) + 1)
	if pay > 0:
		save.scrip += pay
		save.trade_income += pay
		save.record_receipt("far_lantern", "Far Lantern Ferry Collective", {"commuter_fare": 1}, pay, clock, oid)
	BayArchipelagoGrowth.record_commute(save, "far_lantern", 1)
	BayArchipelagoGrowth.record_commute(save, "first_light", 1)
	var rots := int(cs["evening_rotations"])
	var pnm := _resident_name(save, pilot_id)
	var msg := ""
	if rots >= EVENING_ROTATIONS_REQUIRED:
		cs["timetable_open"] = true
		var was_fest := bool(cs.get("festival_active", false))
		if not was_fest:
			cs["festival_active"] = true
			cs["festival_clock"] = clock
		save.chapters["last_ferry_mist"] = {
			"state": "complete",
			"method": "evening_berth",
			"commissioned_clock": float(cs.get("festival_clock", clock)),
		}
		if not was_fest:
			last_radio_speaker = "tessa"
			last_radio_line = "Three honoured evening crossings in a row with %s! Look at those lit terrace windows — the permanent timetable is posted and the Harbour Festival barges are mooring!" % pnm
			msg = "★ Branch A Complete (3/3)! Daily Evening Flights & Lit Windows live + Harbour Festival arrived (+%ds fare)!" % pay
		else:
			msg = "Scheduled Shift #%d Evening Crossing arrived (%s · +%ds fare) — pilot & berth free!" % [int(save.shift_index), pnm, pay]
	else:
		save.chapters["last_ferry_mist"] = {
			"state": "active",
			"method": "evening_berth",
			"commissioned_clock": 0.0,
		}
		msg = "Honoured Evening Rotation %d/3 landed (%s · +%ds fare) — lit passenger window #%d!" % [rots, pnm, pay, int(cs["lit_windows"])]
	last_event_msg = msg
	save.record_completed_op(oid, {"ok": true, "rotations": rots, "pilot_id": pilot_id, "pay": pay, "msg": msg})
	sync_from_save(save, bay_builder)

func commit_or_run_evening_berth(save, bay_builder, _visitors, clock: float, op_id := "") -> Dictionary:
	## Branch A: Reserve regular berth + rested pilot & dispatch 1 shift-bounded timed evening commuter crossing (14 s).
	if save == null or bay_builder == null:
		return {"ok": false, "reason": "No save"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		return save.completed_ops[op_id] as Dictionary
	var cs := ensure_state(save)
	if not op_id.is_empty() and str(cs.get("evening_pending_oid", "")) == op_id:
		return {"ok": true, "in_transit": true, "pilot_id": str(cs.get("evening_pilot_id", "")), "msg": "Evening crossing already underway."}
	if str(cs.get("lee_build_state", "none")) != "none":
		return {"ok": false, "reason": "Branch B (Lee-Side Interchange) already chosen — evening plane stays free!"}
	var has_berth: bool = (bay_builder.count_with_tag("fuel") + bay_builder.count_with_tag("hangar")) >= 1
	if not has_berth:
		return {"ok": false, "reason": "Build a Fuel Dock or Seaplane Hangar to reserve a regular evening berth."}
	if float(cs.get("evening_duty_left_s", 0.0)) > 0.0:
		return {"ok": false, "reason": "Evening ferry crossing underway (%.0fs remaining — %s & berth reserved)." % [
			ceilf(float(cs.get("evening_duty_left_s", 0.0))), _resident_name(save, str(cs.get("evening_pilot_id", ""))),
		]}
	if int(cs.get("evening_last_shift_run", -1)) >= int(save.shift_index):
		return {"ok": false, "reason": "Shift #%d evening crossing already run — next scheduled evening crossing opens on Shift #%d." % [
			int(save.shift_index), int(save.shift_index) + 1,
		]}
	if SkyClock.squall_level(clock) > SQUALL_HOLD_THRESHOLD:
		return {
			"ok": false,
			"wind_held": true,
			"reason": "WIND HOLD: Exposed squall delaying evening seaplane crossing — wait for clear window (or build sheltered Lee Interchange [2]).",
		}
	var cur_pid := str(cs.get("evening_pilot_id", ""))
	var pilot_id := _find_rested_pilot(save, cur_pid)
	if pilot_id.is_empty():
		return {"ok": false, "reason": "Need a rested, non-flying, non-short-shift pilot to honour the evening berth rotation!"}
	var bud := int(cs.get("collective_budget", 0))
	if bud < EVENING_FARE_SCRIP:
		return {"ok": false, "reason": "Collective ferry purse empty (%ds/%ds) — restocks at next shift rollover." % [bud, EVENING_FARE_SCRIP]}
	var oid := op_id if not op_id.is_empty() else "ev_rot_%d_%s" % [int(save.shift_index), save.alloc_lot_id()]
	if save.completed_ops.has(oid):
		return save.completed_ops[oid] as Dictionary
	var used_drum := false
	if int(save.fuel_drums) >= 1:
		save.fuel_drums -= 1
		used_drum = true
	elif int(save.scrip) >= EVENING_FUEL_CASH:
		save.scrip -= EVENING_FUEL_CASH
	else:
		return {"ok": false, "reason": "Need 1 Sealed Fuel Drum or %d scrip fuel for evening commuter rotation." % EVENING_FUEL_CASH}

	cs["evening_pilot_id"] = pilot_id
	cs["evening_duty_left_s"] = EVENING_CROSSING_SECONDS
	cs["evening_last_shift_run"] = int(save.shift_index)
	cs["evening_pending_oid"] = oid
	cs["last_rotation_clock"] = clock
	if int(cs.get("evening_rotations", 0)) < EVENING_ROTATIONS_REQUIRED:
		save.chapters["last_ferry_mist"] = {
			"state": "active",
			"method": "evening_berth",
			"commissioned_clock": 0.0,
		}
	var pnm := _resident_name(save, pilot_id)
	var fuel_txt := "1 Fuel Drum" if used_drum else "%ds fuel" % EVENING_FUEL_CASH
	var next_n := mini(3, int(cs.get("evening_rotations", 0)) + 1)
	var msg := "Dispatched Evening Crossing (%d/3 · %s & berth reserved %.0fs · %s — +%ds fare on arrival)!" % [
		next_n, pnm, EVENING_CROSSING_SECONDS, fuel_txt, EVENING_FARE_SCRIP,
	]
	sync_from_save(save, bay_builder)
	return {"ok": true, "in_transit": true, "pilot_id": pilot_id, "op_id": oid, "msg": msg}

func commission_or_trade_lee_interchange(save, bay_builder, clock: float, op_id := "") -> Dictionary:
	## Branch B: Build the sheltered Lee-Side Barge & Lift Interchange (4 Planks, 2 Fittings, 2 Rope),
	## or once built, trade on its sheltered crossing market (works even during exposed squalls!).
	if save == null:
		return {"ok": false, "reason": "No save"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		return save.completed_ops[op_id] as Dictionary
	var cs := ensure_state(save)
	var lee_st := str(cs.get("lee_build_state", "none"))
	if lee_st == "none":
		if int(cs.get("evening_rotations", 0)) >= EVENING_ROTATIONS_REQUIRED:
			return {"ok": false, "reason": "Branch A (Evening Berth) already commissioned the permanent timetable!"}
		if float(cs.get("evening_duty_left_s", 0.0)) > 0.0:
			return {"ok": false, "reason": "Evening ferry crossing currently underway — wait for pilot & berth to return before starting Lee Interchange."}
		for k in LEE_COST:
			if int(save.resources.get(k, 0)) < int(LEE_COST[k]):
				return {"ok": false, "reason": "Need 4 Planks, 2 Fittings & 2 Rope to build Lee-Side Interchange (have %d Pl, %d Ft, %d Rp)." % [
					int(save.resources.get("planks", 0)), int(save.resources.get("fittings", 0)), int(save.resources.get("rope", 0)),
				]}
		for k in LEE_COST:
			save.resources[k] = int(save.resources[k]) - int(LEE_COST[k])
		cs["lee_build_state"] = "building"
		cs["lee_build_progress"] = 0.0
		cs["evening_pilot_id"] = ""
		save.chapters["last_ferry_mist"] = {"state": "active", "method": "lee_interchange", "commissioned_clock": 0.0}
		sync_from_save(save, bay_builder)
		return {"ok": true, "msg": "Delivered 4 Planks, 2 Fittings & 2 Rope — building Lee-Side Barge & Lift Interchange (12s)!"}
	elif lee_st == "building":
		return {"ok": false, "reason": "Lee-Side Interchange under construction (%d%%) — wait for commissioning." % roundi(float(cs.get("lee_build_progress", 0.0)) * 100.0)}
	# Built -> Sheltered Crossing Market trade (1 Plank + 1 Rope -> +18 scrip from bounded Collective budget, squall-proof!)
	if int(cs.get("lee_market_stock", 0)) <= 0:
		return {"ok": false, "reason": "Lee Crossing Market order book full this shift (0/3 lots left — restocks next shift)."}
	var bud := int(cs.get("collective_budget", 0))
	if bud < LEE_MARKET_PAY:
		return {"ok": false, "reason": "Collective Lee Market purse low (%ds/%ds) — restocks next shift." % [bud, LEE_MARKET_PAY]}
	if int(save.resources.get("planks", 0)) < 1 or int(save.resources.get("rope", 0)) < 1:
		return {"ok": false, "reason": "Need 1 Plank + 1 Rope for Sheltered Lee Crossing Market lot (+%ds)." % LEE_MARKET_PAY}
	var oid := op_id if not op_id.is_empty() else "lee_mkt_%d_%s" % [int(save.shift_index), save.alloc_lot_id()]
	if save.completed_ops.has(oid):
		return save.completed_ops[oid] as Dictionary
	save.resources["planks"] = int(save.resources["planks"]) - 1
	save.resources["rope"] = int(save.resources["rope"]) - 1
	cs["lee_market_stock"] = maxi(0, int(cs["lee_market_stock"]) - 1)
	cs["collective_budget"] = maxi(0, bud - LEE_MARKET_PAY)
	save.scrip += LEE_MARKET_PAY
	save.trade_income += LEE_MARKET_PAY
	save.record_receipt("far_lantern", "Lee-Side Crossing Market", {"planks": 1, "rope": 1}, LEE_MARKET_PAY, clock, oid)
	var out := {
		"ok": true,
		"msg": "Sheltered Lee Crossing Market trade: 1 Plank + 1 Rope -> +%ds (%d/3 lots left · runs in squalls!)." % [LEE_MARKET_PAY, int(cs["lee_market_stock"])],
	}
	save.record_completed_op(oid, out)
	sync_from_save(save, bay_builder)
	return out

func next_actionable_plot_id(save) -> String:
	if save == null:
		return "west_promenade"
	var cs := ensure_state(save)
	var cplots: Dictionary = cs["civic_plots"]
	for want_st in ["building", "offered", "postponed", "unoffered"]:
		for sp in CIVIC_PLOTS:
			var pid := str(sp["id"])
			var st := str((cplots.get(pid, {}) as Dictionary).get("status", "unoffered"))
			if st == want_st:
				return pid
	return "west_promenade"

func respond_civic_plot(plot_id: String, choice: String, save, bay_builder, nav_graph, _clock: float) -> Dictionary:
	## Explicit player consent for surveyed company-land neighbourhood growth plots.
	## choice: "accept_primary" | "accept_alternate" | "postpone"
	if save == null:
		return {"ok": false, "reason": "No save"}
	var sp := plot_spec_for(plot_id)
	if sp.is_empty():
		return {"ok": false, "reason": "Unknown civic plot"}
	var cs := ensure_state(save)
	var pd: Dictionary = cs["civic_plots"][plot_id]
	var cur_st := str(pd.get("status", "unoffered"))
	if cur_st == "unoffered":
		return {"ok": false, "reason": "%s has not been proposed yet — serve a shift or open the evening timetable first." % str(sp["name"])}
	if cur_st in ["building", "built"]:
		return {"ok": false, "reason": "%s is already %s." % [str(sp["name"]), cur_st]}
	if choice == "postpone":
		pd["status"] = "postponed"
		pd["progress"] = 0.0
		sync_from_save(save, bay_builder)
		return {"ok": true, "msg": "Postponed %s — no ground touched, revisit in Timetable [J] whenever ready." % str(sp["name"])}
	var use_alt := (choice == "accept_alternate")
	var chk := check_plot_site(plot_id, use_alt, bay_builder, nav_graph)
	if not bool(chk["ok"]):
		pd["blocked_by"] = str(chk.get("blocked_by", "Blocked"))
		if cur_st == "unoffered":
			pd["status"] = "offered"
		sync_from_save(save, bay_builder)
		return {"ok": false, "blocked": true, "blocked_by": str(chk.get("blocked_by", "")), "reason": str(chk["reason"])}
	for k in CIVIC_PLOT_COST:
		if int(save.resources.get(k, 0)) < int(CIVIC_PLOT_COST[k]):
			return {"ok": false, "reason": "Need 2 Planks + 1 Fitting for %s (have %d Pl, %d Ft)." % [
				str(sp["name"]), int(save.resources.get("planks", 0)), int(save.resources.get("fittings", 0)),
			]}
	for k in CIVIC_PLOT_COST:
		save.resources[k] = int(save.resources[k]) - int(CIVIC_PLOT_COST[k])
	pd["status"] = "building"
	pd["use_alternate"] = use_alt
	pd["progress"] = 0.0
	pd["blocked_by"] = ""
	sync_from_save(save, bay_builder)
	var site_lbl := str(sp["alternate_label"] if use_alt else sp["primary_label"])
	return {"ok": true, "use_alternate": use_alt, "msg": "Consented to %s on %s (-2 Planks, -1 Fitting · 10s build)!" % [str(sp["name"]), site_lbl]}

func fulfil_service_challenge(save, clock: float, op_id := "") -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		return save.completed_ops[op_id] as Dictionary
	var cs := ensure_state(save)
	var ach: Dictionary = cs.get("active_challenge", {})
	if ach.is_empty():
		var sh_i := int(save.shift_index)
		var ch_t: Dictionary = CHALLENGES[sh_i % CHALLENGES.size()]
		ach = {
			"id": str(ch_t["id"]),
			"label": str(ch_t["label"]),
			"shift_index": sh_i,
			"inputs": (ch_t["inputs"] as Dictionary).duplicate(),
			"reward": int(ch_t["reward"]),
			"done": false,
		}
		cs["active_challenge"] = ach
	if bool(ach.get("done", false)):
		return {"ok": false, "reason": "This shift's service challenge is already complete — a new one opens next shift."}
	var rew := int(ach.get("reward", 22))
	var bud := int(cs.get("collective_budget", 0))
	if bud < rew:
		return {"ok": false, "reason": "Collective budget (%ds) below challenge reward (%ds) — wait for shift restock." % [bud, rew]}
	var reqs: Dictionary = ach.get("inputs", {})
	for k in reqs:
		var need := int(reqs[k])
		var have := int(save.fish_baskets) if str(k) == "fish_baskets" else int(save.resources.get(k, 0))
		if have < need:
			return {"ok": false, "reason": "Need %d %s to fulfil %s." % [need, str(k).replace("_", " ").capitalize(), str(ach["label"])]}
	var oid := op_id if not op_id.is_empty() else "srv_ch_%s_%d" % [str(ach["id"]), int(ach.get("shift_index", 0))]
	if save.completed_ops.has(oid):
		return save.completed_ops[oid] as Dictionary
	for k in reqs:
		var need := int(reqs[k])
		if str(k) == "fish_baskets":
			save.fish_baskets -= need
		else:
			save.resources[k] = int(save.resources[k]) - need
	cs["collective_budget"] = maxi(0, bud - rew)
	save.scrip += rew
	save.trade_income += rew
	save.record_receipt("far_lantern", "Archipelago Service Board", reqs, rew, clock, oid)
	ach["done"] = true
	cs["challenges_completed"] = int(cs.get("challenges_completed", 0)) + 1
	var out := {"ok": true, "reward": rew, "msg": "Completed Service Challenge (%s) -> +%d scrip funded!" % [str(ach["id"]), rew]}
	save.record_completed_op(oid, out)
	return out

func choose_or_cycle_ambition(save, choice_id := "") -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	var cs := ensure_state(save)
	if not bool(cs.get("festival_active", false)):
		return {"ok": false, "reason": "Complete Branch A or B to celebrate the Harbour Festival before choosing a Post-Festival Ambition."}
	if bool(cs.get("ambition_complete", false)):
		var done_amb: Dictionary = AMBITIONS.get(str(cs.get("post_festival_choice", "")), {})
		return {"ok": false, "reason": "Post-Festival Ambition '%s' is already certified & permanent — Frontier Expansion is open!" % str(done_amb.get("name", "Ambition"))}
	if int(cs.get("ambition_progress", 0)) > 0:
		var prog_amb: Dictionary = AMBITIONS.get(str(cs.get("post_festival_choice", "")), {})
		return {"ok": false, "reason": "Committed materials already delivered (%d/%d) to '%s' — finish it without losing cargo!" % [
			int(cs.get("ambition_progress", 0)), int(prog_amb.get("target", 3)), str(prog_amb.get("name", "Ambition")),
		]}
	var cur := str(cs.get("post_festival_choice", ""))
	var nxt := choice_id
	if nxt.is_empty() or not nxt in AMBITION_ORDER:
		var idx := AMBITION_ORDER.find(cur)
		for step_a in range(1, AMBITION_ORDER.size() + 1):
			var cand_a := str(AMBITION_ORDER[(idx + step_a) % AMBITION_ORDER.size()])
			if cand_a == "compact_owner" and save.owned_craft.size() > 1:
				continue
			nxt = cand_a
			break
	elif nxt == "compact_owner" and save.owned_craft.size() > 1:
		return {"ok": false, "reason": "Compact Owner-Operated Yard requires owning 1 hull (you own %d). Choose Satellite Foundry Works or All Inhabited Layers instead!" % save.owned_craft.size()}
	cs["post_festival_choice"] = nxt
	if nxt != cur:
		cs["ambition_progress"] = 0
		cs["ambition_complete"] = false
	var amb: Dictionary = AMBITIONS[nxt]
	return {"ok": true, "choice": nxt, "msg": "Post-Festival Ambition set: %s — %s" % [str(amb["name"]), str(amb["summary"])]}

func advance_ambition(save, bay_builder, _clock: float, foot_pos := Vector3.INF) -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	var cs := ensure_state(save)
	if not bool(cs.get("festival_active", false)):
		return {"ok": false, "reason": "Harbour Festival must arrive before advancing a Post-Festival Ambition."}
	var pfc := str(cs.get("post_festival_choice", ""))
	if pfc.is_empty():
		pfc = "satellite_rebuild"
		cs["post_festival_choice"] = pfc
	if bool(cs.get("ambition_complete", false)):
		return {"ok": false, "reason": "Post-Festival Ambition already complete — Frontier Expansion is open & free play continues!"}
	if pfc == "satellite_rebuild":
		if foot_pos != Vector3.INF:
			var lp := foot_pos - FirstLightBay.CENTER
			var at_wharf := (lp.z >= -10.0 and lp.z <= 59.5 and absf(lp.x) <= 22.0 and absf(lp.y - FirstLightBay.DECK_Y) <= 12.0)
			var at_site := Vector2(foot_pos.x - SATELLITE_WORKS_POS.x, foot_pos.z - SATELLITE_WORKS_POS.z).length() <= 28.0
			if not at_wharf and not at_site:
				return {"ok": false, "reason": "Bring the timber & scrap to First Light Wharf Loading Edge (or East Headland site) to dispatch a Satellite Works batch."}
		if int(save.resources.get("planks", 0)) < 2 or int(save.resources.get("scrap", 0)) < 1:
			return {"ok": false, "reason": "Deliver 2 Planks + 1 Scrap for next Satellite Works batch (%d/3)." % int(cs.get("ambition_progress", 0))}
		save.resources["planks"] = int(save.resources["planks"]) - 2
		save.resources["scrap"] = int(save.resources["scrap"]) - 1
		cs["ambition_progress"] = mini(3, int(cs.get("ambition_progress", 0)) + 1)
		var pr := int(cs["ambition_progress"])
		if pr >= 3:
			cs["ambition_complete"] = true
			cs["frontier_unlocked"] = true
			sync_from_save(save, bay_builder)
			return {"ok": true, "complete": true, "msg": "★ Satellite Foundry Works rebuilt by delivered material (3/3) — Frontier Expansion unlocked!"}
		sync_from_save(save, bay_builder)
		return {"ok": true, "progress": pr, "msg": "Dispatched batch %d/3 (2 Planks + 1 Scrap) to Satellite Foundry Works on East Headland!" % pr}
	elif pfc == "all_layers_staffed":
		if save.residents.size() < 2 or int(save.missed_shifts_streak) > 0 or int(save.served_shifts_streak) < 1 or not bool(cs.get("timetable_open", false)) or int(save.shift_index) < 2:
			return {"ok": false, "reason": "Need >= 2 residents, active timetable, >= 2 shifts, 0 missed shifts & >= 1 served shift to certify All Inhabited Layers Staffed."}
		cs["ambition_progress"] = 1
		cs["ambition_complete"] = true
		cs["frontier_unlocked"] = true
		sync_from_save(save, bay_builder)
		return {"ok": true, "complete": true, "msg": "★ Every Inhabited Layer Served Without Missed Relief — Frontier Expansion unlocked!"}
	elif pfc == "compact_owner":
		if save.owned_craft.size() > 1 or int(save.trade_income) < 120 or int(save.shift_index) < 2 or int(save.missed_shifts_streak) > 0:
			return {"ok": false, "reason": "Compact Owner-Operated milestone requires 1 owned hull, >= 120 trade scrip, >= 2 shifts & 0 missed shifts (have %d hulls, %d scrip, shift %d)." % [
				save.owned_craft.size(), int(save.trade_income), int(save.shift_index),
			]}
		cs["ambition_progress"] = 1
		cs["ambition_complete"] = true
		cs["frontier_unlocked"] = true
		sync_from_save(save, bay_builder)
		return {"ok": true, "complete": true, "msg": "★ Compact Owner-Operated Yard thrived through the week — Frontier Expansion unlocked!"}
	return {"ok": false, "reason": "Unknown ambition"}

static func built_pavilions_count(save) -> int:
	if save == null:
		return 0
	var cs := ensure_state(save)
	var n := 0
	for pd in (cs.get("civic_plots", {}) as Dictionary).values():
		if str((pd as Dictionary).get("status", "")) == "built":
			n += 1
	return n

func near_civic_board(foot_pos: Vector3, save) -> String:
	if save == null:
		return ""
	var cs := ensure_state(save)
	if bool(cs.get("queue_board_up", false)) and int(save.missed_shifts_streak) >= 2:
		if absf(foot_pos.y - QUEUE_BOARD_POS.y) <= 2.4 and Vector2(foot_pos.x - QUEUE_BOARD_POS.x, foot_pos.z - QUEUE_BOARD_POS.z).length() <= 4.6:
			return "Inspect Queue Board [J]"
	if str(cs.get("lee_build_state", "none")) == "built":
		if absf(foot_pos.y - LEE_INTERCHANGE_POS.y) <= 2.4 and Vector2(foot_pos.x - LEE_INTERCHANGE_POS.x, foot_pos.z - LEE_INTERCHANGE_POS.z).length() <= 7.2:
			return "Lee Interchange Market & Timetable [J]"
	return ""
