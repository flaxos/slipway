extends PanelContainer
## Living Archipelago · Sprint 09 · Permanent Company Timetable, Evening Crossing Chapter,
## Consent-Checked Neighbourhood Growth Plots, Missed-Shift Queue Board & Post-Festival Ambitions ([J]).

signal action_chosen(action_id: String)
signal close_requested()

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")
const BayCivic = preload("res://game/bay/bay_civic.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const BayFleet = preload("res://game/bay/bay_fleet.gd")
const SkyClock = preload("res://game/sky_clock.gd")

const DEFAULT_STATUS := "Keys [1/2/3] Evening Crossing · [4/5/6] Civic Plot Consent · [7] Service Challenge · [8/9] Post-Festival Ambition · [0] Peaceful Harbour · [J/Esc] Close."

var _head_lbl: Label
var _summary_lbl: Label
var _timetable_lbl: Label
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
	offset_top = -222
	offset_bottom = 222
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 14, 10, true))

	_plate_ok = UiCraft.make_plate_style(Color("#25453d", 0.96), Palette.VERDIGRIS, 8, 4, true, false)
	_plate_off = UiCraft.make_plate_style(Color(Palette.IRON_PANEL, 0.94), Palette.BRASS_DIM, 8, 4, false, false)
	_plate_hover = UiCraft.make_plate_style(Color(Palette.WALNUT, 0.99), Palette.BRASS_BRIGHT, 8, 4, false, false)
	_plate_warn = UiCraft.make_plate_style(Color("#3f2a1d", 0.96), Palette.AMBER_GLOW, 8, 4, true, false)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "COMPANY TIMETABLE & CIVIC LEDGER · THE LAST FERRY BEFORE THE MIST"
	title.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	title.add_theme_font_size_override("font_size", 14)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	var close_b := Button.new()
	close_b.text = "J / Esc · Close"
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

	_summary_lbl = Label.new()
	_summary_lbl.add_theme_color_override("font_color", Palette.SAND_GOLD)
	_summary_lbl.add_theme_font_size_override("font_size", 11)
	_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_summary_lbl)

	_timetable_lbl = Label.new()
	_timetable_lbl.add_theme_color_override("font_color", Color("#a9d8e6"))
	_timetable_lbl.add_theme_font_size_override("font_size", 11)
	_timetable_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_timetable_lbl)

	for aid in ["branch_a_evening", "branch_b_lee", "decline_chapter"]:
		_add_btn(col, aid)

	var plot_row := HBoxContainer.new()
	plot_row.add_theme_constant_override("separation", 6)
	col.add_child(plot_row)
	_add_btn(plot_row, "civic_primary", "[4] Consent Primary Plot", true)
	_add_btn(plot_row, "civic_alternate", "[5] Use Safe Alternate Plot", true)
	_add_btn(plot_row, "civic_postpone", "[6] Postpone Civic Plot", true)

	_add_btn(col, "service_challenge")

	var post_row := HBoxContainer.new()
	post_row.add_theme_constant_override("separation", 6)
	col.add_child(post_row)
	_add_btn(post_row, "choose_ambition", "[8] Choose Post-Festival Ambition", true)
	_add_btn(post_row, "advance_ambition", "[9] Advance / Deliver Ambition", true)

	_add_btn(col, "toggle_peaceful")

	_status_lbl = Label.new()
	_status_lbl.text = DEFAULT_STATUS
	_status_lbl.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_status_lbl)
	hide()

func _add_btn(parent: Control, aid: String, txt := "", expand_h := false) -> void:
	var btn := Button.new()
	btn.text = txt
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

func sync_from(save, civic, bay_builder, visitors, clock: float, sky_clock) -> void:
	if save == null:
		return
	var cs: Dictionary = BayCivic.ensure_state(save)
	var lf: Dictionary = save.chapters.get("last_ferry_mist", {})
	var lfst := str(lf.get("state", "unseen"))
	var lfm := str(lf.get("method", ""))
	var fest := bool(cs.get("festival_active", false))
	var t_open := bool(cs.get("timetable_open", false))
	var q_up := bool(cs.get("queue_board_up", false)) and int(save.missed_shifts_streak) >= 2
	var fc: Dictionary = sky_clock.forecast_at(clock) if sky_clock != null else {"label": "Fair skies"}

	_head_lbl.text = "%s  ·  Shift #%d  ·  Timetable: %s  ·  Festival: %s  ·  Collective Purse: %d scrip  ·  Lit Windows: %d  ·  Sky: %s" % [
		BayVisitors.harbour_display_tier_label(save, bay_builder), int(save.shift_index),
		"OPEN" if t_open else "UNPOSTED",
		"LIT ✓" if fest else "PENDING",
		int(cs.get("collective_budget", 0)), int(cs.get("lit_windows", 0)),
		str(fc.get("label", "Fair skies")),
	]

	var nav_g = visitors.nav_graph if visitors != null else null
	var sum_lines := BayCivic.return_summary_lines(save, bay_builder, nav_g)
	var ms_line := BayVisitors.next_tier_checklist_text(save, bay_builder)
	_summary_lbl.text = "%s  |  RETURN BRIEF · %s" % [
		ms_line, (" | ".join(sum_lines) if not sum_lines.is_empty() else "Harbour calm — all lines & households accounted for."),
	]

	# Permanent Timetable readout (Fleet + Evening Crossing + Shift & Next-Two Weather Windows + Queue Board status)
	var live_r := 0
	for r_raw in save.supply_routes:
		if r_raw is Dictionary and not (str((r_raw as Dictionary).get("stage", "")) in ["paused", "relieved"]):
			live_r += 1
	var cmp := BayCivic.compare_evening_branches(clock)
	var rots := int(cs.get("evening_rotations", 0))
	var ev_duty := float(cs.get("evening_duty_left_s", 0.0))
	var ev_line := "Declined (Free Play)" if lfst == "declined" else (
		"Branch A · Evening Seaplane (%d/3%s · %s)" % [mini(3, rots), " · IN TRANSIT %.0fs" % ceilf(ev_duty) if ev_duty > 0.0 else "", str(cmp["branch_a_status"])] if lfm == "evening_berth" else (
			"Branch B · Lee Barge & Lift (%s)" % str(cmp["branch_b_status"]) if lfm == "lee_interchange" else "Unassigned (Choose [1] Berth, [2] Lee Interchange, or [3] Decline)"
		)
	)
	var next_sh_s := maxi(0, ceili(float(save.shift_next_clock) - clock))
	var w1_fc: Dictionary = sky_clock.forecast_at(clock + 45.0) if sky_clock != null else {"label": "Fair skies"}
	var w2_fc: Dictionary = sky_clock.forecast_at(clock + 90.0) if sky_clock != null else {"label": "Fair skies"}
	var q_txt := " · QUEUE BOARD UP: %s QUIETED" % str(cs.get("quieted_label", "Machine")) if q_up else ""
	_timetable_lbl.text = "TIMETABLE · Fleet %d/%d · Next Shift: %ds · Windows (+45s/%s, +90s/%s) · %s · Pavilions %d/2 · Frontier: %s%s" % [
		live_r, save.owned_craft.size(), next_sh_s,
		str(w1_fc.get("label", "Fair")), str(w2_fc.get("label", "Fair")),
		ev_line, BayCivic.built_pavilions_count(save),
		"OPEN ✓" if bool(cs.get("frontier_unlocked", false)) else "LOCKED (Post-Festival)", q_txt,
	]

	# [1] Branch A (honest actionability check: berth, rested pilot, shift limit, not in transit, no squall, fuel, collective budget)
	var b1: Button = _btns["branch_a_evening"] as Button
	var lee_st := str(cs.get("lee_build_state", "none"))
	var has_berth: bool = bay_builder != null and (bay_builder.count_with_tag("fuel") + bay_builder.count_with_tag("hangar")) >= 1
	var has_pilot: bool = not BayCivic._find_rested_pilot(save, str(cs.get("evening_pilot_id", ""))).is_empty()
	var has_fuel: bool = int(save.fuel_drums) >= 1 or int(save.scrip) >= BayCivic.EVENING_FUEL_CASH
	var shift_avail: bool = int(cs.get("evening_last_shift_run", -1)) < int(save.shift_index)
	var can_a := (lee_st == "none") and has_berth and has_pilot and has_fuel and shift_avail and ev_duty <= 0.0 and not bool(cmp["squall_active"]) and int(cs.get("collective_budget", 0)) >= BayCivic.EVENING_FARE_SCRIP
	if lee_st != "none":
		b1.text = "[1] Branch A · Closed — Evening Plane Freed by Lee Interchange"
	elif ev_duty > 0.0:
		b1.text = "[1] Branch A · Evening Ferry UNDERWAY (%s · %.0fs · Pilot & Berth Reserved)" % [BayCivic._resident_name(save, str(cs.get("evening_pilot_id", ""))), ceilf(ev_duty)]
	elif bool(cmp["squall_active"]):
		b1.text = "[1] Branch A · Evening Seaplane Crossing (%d/3) — WIND HOLD (Squall)" % mini(3, rots)
	elif not shift_avail:
		b1.text = "[1] Branch A · Shift #%d Evening Crossing Complete (Next opens Shift #%d)" % [int(save.shift_index), int(save.shift_index) + 1]
	elif rots >= BayCivic.EVENING_ROTATIONS_REQUIRED:
		b1.text = "[1] Branch A · Run Scheduled Shift #%d Evening Crossing (Rested Pilot + Fuel -> +10 scrip)" % int(save.shift_index)
	else:
		b1.text = "[1] Branch A · Run Evening Crossing (%d/3 · Rested Pilot + Fuel -> +10 scrip & Lit Window)" % rots
	b1.add_theme_stylebox_override("normal", _plate_warn if ev_duty > 0.0 else (_plate_ok if can_a else _plate_off))

	# [2] Branch B
	var b2: Button = _btns["branch_b_lee"] as Button
	if lee_st == "none":
		if rots >= BayCivic.EVENING_ROTATIONS_REQUIRED:
			b2.text = "[2] Branch B · Closed — Branch A Permanent Berth Active"
			b2.add_theme_stylebox_override("normal", _plate_off)
		elif ev_duty > 0.0:
			b2.text = "[2] Branch B · Wait for Active Evening Crossing to Land"
			b2.add_theme_stylebox_override("normal", _plate_off)
		else:
			var can_b_mat := int(save.resources.get("planks", 0)) >= 4 and int(save.resources.get("fittings", 0)) >= 2 and int(save.resources.get("rope", 0)) >= 2
			b2.text = "[2] Branch B · Build Lee-Side Barge & Lift Interchange (4 Pl, 2 Ft, 2 Rp · Frees Evening Plane)"
			b2.add_theme_stylebox_override("normal", _plate_ok if can_b_mat else _plate_off)
	elif lee_st == "building":
		b2.text = "[2] Branch B · Lee-Side Interchange Building (%d%%)" % roundi(float(cs.get("lee_build_progress", 0.0)) * 100.0)
		b2.add_theme_stylebox_override("normal", _plate_warn)
	else:
		var lots_l := int(cs.get("lee_market_stock", 0))
		var can_lt := lots_l > 0 and int(save.resources.get("planks", 0)) >= 1 and int(save.resources.get("rope", 0)) >= 1 and int(cs.get("collective_budget", 0)) >= BayCivic.LEE_MARKET_PAY
		b2.text = "[2] Branch B · Lee Sheltered Crossing Market (1 Pl + 1 Rp -> +18 scrip · %d/3 left · Squall-Proof)" % lots_l
		b2.add_theme_stylebox_override("normal", _plate_ok if can_lt else _plate_off)

	# [3] Decline chapter
	var b3: Button = _btns["decline_chapter"] as Button
	var b3_locked := lfst in ["complete", "declined"] or ev_duty > 0.0 or lee_st != "none"
	b3.text = "[3] Evening Crossing Prompt — %s" % (
		"COMPLETED ✓" if lfst == "complete" else (
			"DECLINED (Festival & Frontier paused — choose [1] or [2] anytime to resume)" if lfst == "declined" else (
				"IN PROGRESS (Wait for crossing / build)" if (ev_duty > 0.0 or lee_st != "none") else "Decline Evening Crossing (Free Play · pauses Harbour Festival until [1]/[2] chosen)"
			)
		)
	)
	b3.add_theme_stylebox_override("normal", _plate_off if b3_locked else _plate_warn)

	# [4/5/6] Consent-checked Neighbourhood Growth Plots
	var pid: String = str(civic.next_actionable_plot_id(save)) if civic != null else "west_promenade"
	var psp := BayCivic.plot_spec_for(pid)
	var pdict: Dictionary = (cs.get("civic_plots", {}) as Dictionary).get(pid, {})
	var pst := str(pdict.get("status", "unoffered"))
	var chk_p := BayCivic.check_plot_site(pid, false, bay_builder, nav_g)
	var chk_a := BayCivic.check_plot_site(pid, true, bay_builder, nav_g)
	var has_pmat := int(save.resources.get("planks", 0)) >= 2 and int(save.resources.get("fittings", 0)) >= 1
	var b4: Button = _btns["civic_primary"] as Button
	var b5: Button = _btns["civic_alternate"] as Button
	var b6: Button = _btns["civic_postpone"] as Button
	if pst == "built":
		b4.text = "[4] %s BUILT ✓" % str(psp.get("name", pid))
		b5.text = "[5] Alternate Unused"
		b6.text = "[6] All Plots Settled"
		b4.add_theme_stylebox_override("normal", _plate_off)
		b5.add_theme_stylebox_override("normal", _plate_off)
		b6.add_theme_stylebox_override("normal", _plate_off)
	elif pst == "building":
		b4.text = "[4] Building %s (%d%%)" % [str(psp.get("name", pid)), roundi(float(pdict.get("progress", 0.0)) * 100.0)]
		b5.text = "[5] Site Reserved"
		b6.text = "[6] In Progress"
		b4.add_theme_stylebox_override("normal", _plate_warn)
		b5.add_theme_stylebox_override("normal", _plate_off)
		b6.add_theme_stylebox_override("normal", _plate_off)
	elif pst == "unoffered":
		b4.text = "[4] %s — Not Yet Proposed" % str(psp.get("name", pid))
		b5.text = "[5] Serve a Shift to Unlock"
		b6.text = "[6] Postpone (None Pending)"
		b4.add_theme_stylebox_override("normal", _plate_off)
		b5.add_theme_stylebox_override("normal", _plate_off)
		b6.add_theme_stylebox_override("normal", _plate_off)
	else:
		if bool(chk_p["ok"]):
			b4.text = "[4] Consent %s (2 Pl+1 Ft)" % str(psp.get("primary_label", "Primary"))
			b4.add_theme_stylebox_override("normal", _plate_ok if has_pmat else _plate_off)
		else:
			b4.text = "[4] BLOCKED (%s)" % str(chk_p.get("blocked_by", "Occupied"))
			b4.add_theme_stylebox_override("normal", _plate_warn)
		b5.text = "[5] Safe Alternate (%s · 2 Pl+1 Ft)" % ("OK" if bool(chk_a["ok"]) else "Blocked")
		b5.add_theme_stylebox_override("normal", _plate_ok if (bool(chk_a["ok"]) and has_pmat) else _plate_off)
		b6.text = "[6] Postpone %s" % str(psp.get("name", "Plot"))
		b6.add_theme_stylebox_override("normal", _plate_ok)

	# [7] Service Challenge (honest stock & budget check!)
	var b7: Button = _btns["service_challenge"] as Button
	var ach: Dictionary = cs.get("active_challenge", {})
	var ch_spec: Dictionary = ach if not ach.is_empty() else (BayCivic.CHALLENGES[int(save.shift_index) % BayCivic.CHALLENGES.size()] as Dictionary)
	var ch_done := not ach.is_empty() and bool(ach.get("done", false))
	var can_ch := (not ch_done) and int(cs.get("collective_budget", 0)) >= int(ch_spec.get("reward", 22))
	if can_ch:
		var reqs: Dictionary = ch_spec.get("inputs", {})
		for rk in reqs:
			var have_r := int(save.fish_baskets) if str(rk) == "fish_baskets" else int(save.resources.get(rk, 0))
			if have_r < int(reqs[rk]):
				can_ch = false
				break
	if ch_done:
		b7.text = "[7] Shift Service Challenge COMPLETE ✓ (Total: %d · next challenge on shift rollover)" % int(cs.get("challenges_completed", 0))
		b7.add_theme_stylebox_override("normal", _plate_off)
	else:
		b7.text = "[7] Fulfil Challenge: %s (Done: %d)" % [str(ch_spec.get("label", "")), int(cs.get("challenges_completed", 0))]
		b7.add_theme_stylebox_override("normal", _plate_ok if can_ch else _plate_off)

	# [8/9] Post-Festival Ambitions (honest completion & requirement checks!)
	var pfc := str(cs.get("post_festival_choice", ""))
	var b8: Button = _btns["choose_ambition"] as Button
	var b9: Button = _btns["advance_ambition"] as Button
	if not fest:
		b8.text = "[8] Post-Festival Ambition (Opens after Festival)"
		b9.text = "[9] Advance Ambition (Locked)"
		b8.add_theme_stylebox_override("normal", _plate_off)
		b9.add_theme_stylebox_override("normal", _plate_off)
	else:
		var amb: Dictionary = BayCivic.AMBITIONS.get(pfc, {})
		var amb_done := bool(cs.get("ambition_complete", false))
		var amb_prog := int(cs.get("ambition_progress", 0))
		var amb_lock := amb_done or amb_prog > 0
		var hull_warn := " (⚠ Requires 1 hull; you own %d — press [8] to switch)" % save.owned_craft.size() if (pfc == "compact_owner" and save.owned_craft.size() > 1 and not amb_done) else ""
		b8.text = "[8] Ambition: %s%s%s" % [
			str(amb.get("name", "Pick Post-Festival Ambition")) if not pfc.is_empty() else "Pick Post-Festival Ambition",
			" (Certified ✓)" if amb_done else (" (In Progress %d/%d)" % [amb_prog, int(amb.get("target", 3))] if amb_prog > 0 else ""),
			hull_warn,
		]
		b8.add_theme_stylebox_override("normal", _plate_off if amb_lock else _plate_ok)
		if amb_done:
			b9.text = "[9] Ambition COMPLETE ✓ · Frontier Open"
			b9.add_theme_stylebox_override("normal", _plate_off)
		else:
			var can_adv := false
			var eff_pfc := pfc if not pfc.is_empty() else "satellite_rebuild"
			if eff_pfc == "satellite_rebuild":
				can_adv = int(save.resources.get("planks", 0)) >= 2 and int(save.resources.get("scrap", 0)) >= 1
			elif eff_pfc == "all_layers_staffed":
				can_adv = save.residents.size() >= 2 and int(save.missed_shifts_streak) == 0 and int(save.served_shifts_streak) >= 1 and t_open and int(save.shift_index) >= 2
			elif eff_pfc == "compact_owner":
				can_adv = save.owned_craft.size() <= 1 and int(save.trade_income) >= 120 and int(save.shift_index) >= 2 and int(save.missed_shifts_streak) == 0
			b9.text = "[9] Advance at Wharf (%d/%d)" % [int(cs.get("ambition_progress", 0)), int(amb.get("target", 3))]
			b9.add_theme_stylebox_override("normal", _plate_ok if can_adv else _plate_off)

	# [0] Peaceful Harbour Toggle
	var b0: Button = _btns["toggle_peaceful"] as Button
	b0.text = "[0] Peaceful Harbour (Turn Away from Optional Danger): %s" % ("ON · NO RAIDS" if save.peaceful_harbour else "OFF · RAIDS ACTIVE")
	b0.add_theme_stylebox_override("normal", _plate_ok if save.peaceful_harbour else _plate_warn)
