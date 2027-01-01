extends PanelContainer
## Sprint P8 + Living Archipelago Sprint 07 ("Two wakes") ·
## Dark-iron & burnished brass Fleet Hangar, Hull Berths, Maintenance Trestle,
## Exclusive Pilot Dispatch, Divert / Take Over / Relieve & Crown Strip Express Panel.

signal action_chosen(action_id: String)
signal close_requested()

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")
const BayFleet = preload("res://game/bay/bay_fleet.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")

const DEFAULT_STATUS := "Keys [1-4] Buy/Fly Hull · [5-0] Dispatch Finite Routes · [S] Standing/Reserve · [M] Service · [D/T/R/P] Divert, Take Over, Stand Down & Relief Swap."

var _head_lbl: Label
var _roster_lbl: Label
var _status_lbl: Label
var _btns: Dictionary = {}
var _plate_ok: StyleBoxFlat
var _plate_off: StyleBoxFlat
var _plate_hover: StyleBoxFlat
var _plate_warn: StyleBoxFlat

func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -465
	offset_right = 465
	offset_top = -312
	offset_bottom = 344
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 14, 10, true))

	_plate_ok = UiCraft.make_plate_style(Color("#25453d", 0.96), Palette.VERDIGRIS, 8, 4, true, false)
	_plate_off = UiCraft.make_plate_style(Color(Palette.IRON_PANEL, 0.94), Palette.BRASS_DIM, 8, 4, false, false)
	_plate_hover = UiCraft.make_plate_style(Color(Palette.WALNUT, 0.99), Palette.BRASS_BRIGHT, 8, 4, false, false)
	_plate_warn = UiCraft.make_plate_style(Color("#3f2a1d", 0.96), Palette.AMBER_GLOW, 8, 4, true, false)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "SEAPLANE HANGAR SLIP · FLEET BERTHS, MAINTENANCE & SCHEDULED FLIGHTS"
	title.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	title.add_theme_font_size_override("font_size", 14)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	var close_b := Button.new()
	close_b.text = "G / Esc · Close"
	close_b.focus_mode = Control.FOCUS_NONE
	close_b.add_theme_font_size_override("font_size", 11)
	close_b.add_theme_color_override("font_color", Palette.PARCHMENT)
	close_b.add_theme_stylebox_override("normal", _plate_off)
	close_b.add_theme_stylebox_override("hover", _plate_hover)
	close_b.pressed.connect(func() -> void: close_requested.emit())
	head.add_child(close_b)

	_head_lbl = Label.new()
	_head_lbl.add_theme_color_override("font_color", Color("#b8e6d2"))
	_head_lbl.add_theme_font_size_override("font_size", 11)
	col.add_child(_head_lbl)

	_roster_lbl = Label.new()
	_roster_lbl.add_theme_color_override("font_color", Palette.SAND_GOLD)
	_roster_lbl.add_theme_font_size_override("font_size", 11)
	_roster_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_roster_lbl)

	var rows_scroll := ScrollContainer.new()
	rows_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(rows_scroll)

	var rows_box := VBoxContainer.new()
	rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows_box.add_theme_constant_override("separation", 4)
	rows_scroll.add_child(rows_box)

	var ids := [
		"craft:albatross", "craft:moth", "craft:gannet", "craft:sovereign",
		"route:moth:wrens", "route:albatross:kiln", "route:gannet:kiln", "route:sovereign:wrens",
		"route:moth:jacks", "route:moth:crown_express",
	]
	for aid in ids:
		_add_btn(rows_box, aid, "", true)

	var ops_row := HBoxContainer.new()
	ops_row.add_theme_constant_override("separation", 6)
	col.add_child(ops_row)
	_add_btn(ops_row, "maint:due", "[M] Service Due Hull (1 Fitting)", true)
	_add_btn(ops_row, "ops:policy", "[S] Policy: Standing (Keep 2 Reserve)", true)

	var ops_row2 := HBoxContainer.new()
	ops_row2.add_theme_constant_override("separation", 6)
	col.add_child(ops_row2)
	_add_btn(ops_row2, "ops:divert_home", "[D] Divert Home", true)
	_add_btn(ops_row2, "ops:takeover", "[T] Take Over", true)
	_add_btn(ops_row2, "ops:relieve", "[R] Stand Down", true)
	_add_btn(ops_row2, "ops:swap_pilot", "[P] Swap Relief Pilot", true)

	_status_lbl = Label.new()
	_status_lbl.text = DEFAULT_STATUS
	_status_lbl.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_status_lbl)
	hide()

func _add_btn(parent: Control, aid: String, label_txt := "", expand_h := false) -> void:
	var btn := Button.new()
	btn.text = label_txt
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 11)
	btn.add_theme_color_override("font_color", Palette.PARCHMENT)
	btn.add_theme_color_override("font_hover_color", Palette.BRASS_BRIGHT)
	btn.add_theme_stylebox_override("normal", _plate_ok)
	btn.add_theme_stylebox_override("hover", _plate_hover)
	if expand_h:
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(func() -> void: action_chosen.emit(aid))
	parent.add_child(btn)
	_btns[aid] = btn

func set_status(msg: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg

func reset_status() -> void:
	if _status_lbl != null:
		_status_lbl.text = DEFAULT_STATUS

static func _hub_finite_stock_ok(save, hid: String) -> bool:
	if save == null:
		return false
	var actual_hub := "kiln" if hid == "crown_express" else hid
	var hs: Dictionary = NeighbourHubs.ensure_hub_state(save, actual_hub)
	match hid:
		"jacks": return int(hs.get("timber_lots", 0)) >= 1
		"wrens": return int(hs.get("silk_lots", 0)) >= 1
		"kiln": return int(hs.get("ore_bins", 0)) >= 2
		"crown_express": return int(hs.get("open_orders", 0)) >= 1 and int(hs.get("ore_bins", 0)) >= 2
	return true

static func _leg_input_shortfall(save, cid: String, hid: String, min_reserve: int) -> String:
	var rspec := BayFleet.route_spec_for(hid)
	if rspec.is_empty():
		return "Unknown route"
	var sp := BayFleet.spec_for(cid)
	var lots := maxi(1, int(sp.get("ai_yield_mult", 1)))
	var out_base: Dictionary = rspec.get("outbound_per_lot", {})
	for k in out_base:
		var need := int(out_base[k]) * lots
		var have := int(save.resources.get(k, 0))
		if have - need < min_reserve:
			return "Need %d %s (+%d res)" % [need, str(k).replace("_", " "), min_reserve] if min_reserve > 0 else "Need %d %s" % [need, str(k).replace("_", " ")]
	var scrip_req := int(rspec.get("outbound_scrip_per_lot", 0)) * lots
	var fuel_cash := 0 if int(save.fuel_drums) >= 1 else BayFleet.FUEL_DRUM_CASH_FALLBACK
	if int(save.scrip) < scrip_req + fuel_cash:
		return "Need %d scrip (%d + %d fuel)" % [scrip_req + fuel_cash, scrip_req, fuel_cash]
	return ""

func sync_from(save, fleet, bay_builder = null, visitors = null, policy_standing := true, min_reserve := 2) -> void:
	if save == null:
		return
	BayFleet.ensure_hull_states(save)
	var active_sp: Dictionary = BayFleet.spec_for(save.craft_id)
	var sling_cap: int = BayFleet.sling_cap_for(save.craft_id)
	var deliv_n: int = int(fleet.deliveries_total) if fleet != null else 0
	var free_ps := BayFleet.free_pilot_ids(save)
	var idle_h := BayFleet.idle_playable_hulls(save)
	var active_flights := 0
	for r_raw in save.supply_routes:
		if r_raw is Dictionary and not (str((r_raw as Dictionary).get("stage", "")) in ["paused", "relieved"]):
			active_flights += 1
	_head_lbl.text = "Active Slip: %s (%d Pods)  ·  Fleet: %d/4 (%d idle)  ·  Live Flights: %d (Done: %d)  ·  Free Pilots: %d/%d  ·  Fuel: %d Drums  ·  Scrip: %d" % [
		str(active_sp["name"]), sling_cap, save.owned_craft.size(), idle_h.size(), active_flights, deliv_n, free_ps.size(), save.residents.size(), int(save.fuel_drums), save.scrip,
	]
	var next_pilot_warn := ""
	if not free_ps.is_empty():
		var np_id := free_ps[0]
		var w_txt := str(visitors.crew_abandon_warning(np_id, save, bay_builder)) if (visitors != null and visitors.has_method("crew_abandon_warning")) else ""
		next_pilot_warn = "Next Pilot: %s%s" % [BayFleet.resident_name_for(save, np_id), (" · [!] " + w_txt) if not w_txt.is_empty() else ""]
	else:
		next_pilot_warn = "No free pilots available (recruit crew or stand down an active flight)"
	var paused_notes: Array[String] = []
	for r_raw in save.supply_routes:
		if r_raw is Dictionary and str((r_raw as Dictionary).get("stage", "")) == "paused":
			var pr_d: Dictionary = r_raw
			var p_cid_raw := str(pr_d.get("craft_id", ""))
			var p_cid := p_cid_raw.capitalize()
			var p_hid := str(pr_d.get("hub_id", ""))
			var p_reason := str(pr_d.get("pause_reason", ""))
			if ("0 available" in p_reason or "0 open" in p_reason) and _hub_finite_stock_ok(save, p_hid):
				var p_short := _leg_input_shortfall(save, p_cid_raw, p_hid, min_reserve)
				if not p_short.is_empty():
					paused_notes.append("%s PAUSED (%s restocked; %s)" % [p_cid, p_hid.capitalize(), p_short])
				elif idle_h.size() <= 1:
					paused_notes.append("%s PAUSED (%s restocked; keep 1 hull free)" % [p_cid, p_hid.capitalize()])
				elif free_ps.is_empty():
					paused_notes.append("%s PAUSED (%s restocked; need free pilot)" % [p_cid, p_hid.capitalize()])
				else:
					paused_notes.append("%s READY (%s restocked — press key to re-dispatch)" % [p_cid, p_hid.capitalize()])
			else:
				paused_notes.append("%s PAUSED: %s" % [p_cid, p_reason])
	_roster_lbl.text = next_pilot_warn + (("  |  " + " ; ".join(paused_notes)) if not paused_notes.is_empty() else "")

	var craft_order := ["albatross", "moth", "gannet", "sovereign"]
	var due_cid := ""
	var worn_cid := ""
	for i in craft_order.size():
		var cid: String = str(craft_order[i])
		var sp: Dictionary = BayFleet.CRAFT_SPECS[cid]
		var owned: bool = (cid in save.owned_craft)
		var active: bool = (save.craft_id == cid)
		var hst := BayFleet.hull_state(save, cid)
		var rots := int(hst.get("rotations", 0))
		var sd := bool(hst.get("service_due", false))
		var in_m := bool(hst.get("in_maintenance", false))
		if owned and not in_m and not BayFleet.is_craft_ai_locked(save, cid):
			if sd and due_cid.is_empty():
				due_cid = cid
			elif rots > 0 and worn_cid.is_empty():
				worn_cid = cid
		var rt := BayFleet.active_route_for_craft(save, cid)
		var tag := ""
		if not owned:
			tag = "%d scrip · Buy & Fly" % int(sp["cost_scrip"])
		elif in_m:
			tag = "IN MAINTENANCE (%.0fs)" % float(hst.get("maint_left_s", 0.0))
		elif not rt.is_empty():
			var spd_m := maxf(0.4, float(sp.get("ai_speed_mult", 1.0)) * (BayFleet.SERVICE_SLOW_MULT if sd else 1.0))
			var dur_est := maxf(1.0, float(BayFleet.route_spec_for(str(rt.get("hub_id", "wrens"))).get("base_flight_s", 18.0)) / spd_m)
			var eta_s := maxi(1, roundi(dur_est * maxf(0.0, 1.0 - float(rt.get("progress", 0.0)))))
			tag = "FLYING %s [%s · %s · ~%ds]" % [str(rt["hub_id"]).to_upper(), str(rt["stage"]).to_upper(), BayFleet.resident_name_for(save, str(rt.get("pilot_id", ""))), eta_s]
		elif active:
			tag = "ACTIVE SLIP [OK] · %d/%d rot%s" % [rots, BayFleet.SERVICE_DUE_ROTATIONS, " · SERVICE DUE" if sd else ""]
		else:
			tag = "BERTHED (%s) · %d/%d rot%s" % [str(hst.get("berth_id", "berth2")), rots, BayFleet.SERVICE_DUE_ROTATIONS, " · SERVICE DUE" if sd else ""]
		var btn: Button = _btns["craft:" + cid] as Button
		btn.text = "[%d] %s (%s) — %s" % [i + 1, str(sp["name"]), str(sp["role"]), tag]
		btn.add_theme_stylebox_override("normal", _plate_warn if sd or in_m else (_plate_ok if owned else _plate_off))
	if due_cid.is_empty():
		due_cid = worn_cid

	var kiln_walked := bool((save.hub_states.get("kiln", {}) as Dictionary).get("crown_lift_walked", false))
	var wrens_walked := bool((save.hub_states.get("wrens", {}) as Dictionary).get("crown_walked", false))
	var route_defs := [
		["route:moth:wrens", 5, "moth", "wrens", "Moth <-> Wren's (2 Planks -> +2 Silk · 4 scrip share)"],
		["route:albatross:kiln", 6, "albatross", "kiln", "Albatross <-> Kiln (12 scrip -> +2 Ore · 5 scrip share)"],
		["route:gannet:kiln", 7, "gannet", "kiln", "Gannet Mk.II <-> Kiln Express (12 scrip -> +2 Ore +10 scrip Express Bonus)"],
		["route:sovereign:wrens", 8, "sovereign", "wrens", "Sovereign-6 <-> Wren's Heavy (4 Planks -> +4 Silk · Water Only)"],
		["route:moth:jacks", 9, "moth", "jacks", "Moth <-> Barnacle Jack's (1 Rope -> +4 Timber · 3 scrip share)"],
		["route:moth:crown_express", 0, "moth", "crown_express", "Moth Crown Strip Express (Wren's Crown <-> Kiln Crown · Parts -> Ore)"],
	]
	for rd in route_defs:
		var aid := str(rd[0])
		var key_n := int(rd[1])
		var cid := str(rd[2])
		var hid := str(rd[3])
		var desc := str(rd[4])
		var rt_c := BayFleet.active_route_for_craft(save, cid)
		var hub_ok := _hub_finite_stock_ok(save, hid)
		var short_msg := _leg_input_shortfall(save, cid, hid, min_reserve)
		var rtag := ""
		var can_r := false
		if not rt_c.is_empty():
			var rt_hid := str(rt_c.get("hub_id", ""))
			if rt_hid == hid:
				var sd_r := bool(BayFleet.hull_state(save, cid).get("service_due", false))
				var spd_r := maxf(0.4, float(BayFleet.spec_for(cid).get("ai_speed_mult", 1.0)) * (BayFleet.SERVICE_SLOW_MULT if sd_r else 1.0))
				var dur_r := maxf(1.0, float(BayFleet.route_spec_for(hid).get("base_flight_s", 18.0)) / spd_r)
				var eta_r := maxi(1, roundi(dur_r * maxf(0.0, 1.0 - float(rt_c.get("progress", 0.0)))))
				rtag = "RUNNING (%s · %d%% · ~%ds)" % [str(rt_c.get("stage", "outbound")).to_upper(), roundi(float(rt_c.get("progress", 0.0)) * 100.0), eta_r]
				can_r = true
			else:
				rtag = "%s busy on %s" % [str(BayFleet.spec_for(cid)["name"]), rt_hid.to_upper()]
				can_r = false
		elif not cid in save.owned_craft:
			rtag = "Commission %s first" % str(BayFleet.spec_for(cid)["name"])
		elif hid == "crown_express" and (not kiln_walked or not wrens_walked):
			rtag = "Walk Wren's & Kiln Crown lifts [Z] first"
		elif idle_h.size() <= 1:
			rtag = "Keep 1 playable hull free"
		elif free_ps.is_empty():
			rtag = "Need free pilot"
		elif not hub_ok:
			rtag = "Hub stock empty (restocks next shift)"
		elif not short_msg.is_empty():
			rtag = short_msg
		else:
			rtag = "Dispatch %s" % BayFleet.resident_name_for(save, free_ps[0])
			can_r = true
		var b_r: Button = _btns[aid] as Button
		b_r.text = "[%d] %s — %s" % [key_n, desc, rtag]
		b_r.add_theme_stylebox_override("normal", _plate_ok if can_r else _plate_off)

	var mb: Button = _btns["maint:due"] as Button
	mb.text = "[M] Service %s (1 Fitting)" % str(BayFleet.spec_for(due_cid)["name"]) if not due_cid.is_empty() else "[M] All Hulls Fresh"
	mb.add_theme_stylebox_override("normal", _plate_warn if not due_cid.is_empty() else _plate_off)

	var pb: Button = _btns["ops:policy"] as Button
	pb.text = "[S] Policy: Standing (Keep %d Reserve)" % min_reserve if policy_standing else "[S] Policy: One-Shot (Single Run)"
	pb.add_theme_stylebox_override("normal", _plate_ok if policy_standing else _plate_off)

	for op_id in ["ops:divert_home", "ops:takeover", "ops:relieve"]:
		(_btns[op_id] as Button).add_theme_stylebox_override("normal", _plate_ok if active_flights > 0 else _plate_off)
	var sp_b: Button = _btns["ops:swap_pilot"] as Button
	sp_b.text = "[P] Swap Relief (%s)" % BayFleet.resident_name_for(save, free_ps[0]) if (active_flights > 0 and not free_ps.is_empty()) else "[P] Swap Relief Pilot"
	sp_b.add_theme_stylebox_override("normal", _plate_ok if (active_flights > 0 and not free_ps.is_empty()) else _plate_off)
