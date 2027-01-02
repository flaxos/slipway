extends PanelContainer
## Sprint P5 + Sprint 03 · Dark-iron & brass modal for Visiting Seaplane Trades, Blueprints,
## Reef Fish Seller, Lantern Tavern Kitchen, Commuter Settlement Consent & Crew Job Board.

signal action_chosen(code: String)
signal close_requested()

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")

const MAX_JOB_ROWS := 6

var _head_lbl: Label
var _society_lbl: Label
var _milestone_lbl: Label
var _chapter_lbl: Label
var _status_lbl: Label
var _commuter_box: VBoxContainer
var _commuter_lbl: Label
var _rows: Dictionary = {}
var _plate_ok: StyleBoxFlat
var _plate_off: StyleBoxFlat
var _plate_hover: StyleBoxFlat
var _plate_warn: StyleBoxFlat

func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -425
	offset_right = 425
	offset_top = -312
	offset_bottom = 312
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 12, 8, true))

	_plate_ok = UiCraft.make_plate_style(Color("#25453d", 0.96), Palette.VERDIGRIS, 8, 3, true, false)
	_plate_off = UiCraft.make_plate_style(Color(Palette.IRON_PANEL, 0.94), Palette.BRASS_DIM, 8, 3, false, false)
	_plate_hover = UiCraft.make_plate_style(Color(Palette.WALNUT, 0.99), Palette.BRASS_BRIGHT, 8, 3, false, false)
	_plate_warn = UiCraft.make_plate_style(Color("#3f2a1d", 0.96), Palette.AMBER_GLOW, 8, 3, true, false)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "HARBOUR VISITOR BOARD · TRADE, GALLEY, SETTLEMENT & CREW"
	title.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	title.add_theme_font_size_override("font_size", 14)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	var close_b := Button.new()
	close_b.text = "T / Esc · Close"
	close_b.focus_mode = Control.FOCUS_NONE
	close_b.add_theme_font_size_override("font_size", 11)
	close_b.add_theme_color_override("font_color", Palette.PARCHMENT)
	close_b.add_theme_stylebox_override("normal", _plate_off)
	close_b.add_theme_stylebox_override("hover", _plate_hover)
	close_b.pressed.connect(func() -> void: close_requested.emit())
	head.add_child(close_b)

	_head_lbl = Label.new()
	_head_lbl.add_theme_color_override("font_color", Color("#b8e6d2"))
	_head_lbl.add_theme_font_size_override("font_size", 12)
	col.add_child(_head_lbl)

	_society_lbl = Label.new()
	_society_lbl.add_theme_color_override("font_color", Palette.SAND_GOLD)
	_society_lbl.add_theme_font_size_override("font_size", 11)
	col.add_child(_society_lbl)

	_milestone_lbl = Label.new()
	_milestone_lbl.add_theme_color_override("font_color", Color("#9be8cf"))
	_milestone_lbl.add_theme_font_size_override("font_size", 10)
	col.add_child(_milestone_lbl)

	for i in BayVisitors.TRADES.size():
		var tr: Dictionary = BayVisitors.TRADES[i]
		_add_row(col, str(tr["id"]), "[%d] %s  ->  +%d scrip" % [i + 1, str(tr["label"]), int(tr["scrip"])])
	_add_row(col, "bp_tier2_social", "[4] Buy Tavern & Bunkhouse Blueprint (15 scrip)")
	_add_row(col, "hire_crew", "[5] Recruit Resident Harbour Specialist (20 scrip)")

	# Sprint 03 · Reef Fish Seller & Lantern Tavern Kitchen Actions
	var prov_hdr := Label.new()
	prov_hdr.text = "PROVISIONS & TAVERN GALLEY · 1 FISH BASKET -> 4 SHIFT MEALS"
	prov_hdr.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	prov_hdr.add_theme_font_size_override("font_size", 11)
	col.add_child(prov_hdr)

	var prov_row := HBoxContainer.new()
	prov_row.add_theme_constant_override("separation", 6)
	col.add_child(prov_row)
	_add_row(prov_row, "buy_fish_scrip", "[9] Buy Fish Basket (6 scrip)", true)
	_add_row(prov_row, "barter_fish_wood", "[0] Barter Fish (2 Wood)", true)
	_add_row(prov_row, "cook_meals", "[O] Cook Tavern Supper", true)
	_add_row(prov_row, "barter_fuel_wood", "[P] Barter Fuel Drum (2 Wood)", true)

	# Sprint 03 · Commuter Settlement Consent Box (only visible when commuter offer/route exists)
	_commuter_box = VBoxContainer.new()
	_commuter_box.add_theme_constant_override("separation", 3)
	_commuter_box.visible = false
	col.add_child(_commuter_box)
	_commuter_lbl = Label.new()
	_commuter_lbl.add_theme_color_override("font_color", Color("#ffe09c"))
	_commuter_lbl.add_theme_font_size_override("font_size", 11)
	_commuter_box.add_child(_commuter_lbl)
	var com_btns := HBoxContainer.new()
	com_btns.add_theme_constant_override("separation", 6)
	_commuter_box.add_child(com_btns)
	_add_row(com_btns, "commuter_accept", "[Y] Accept to Settle (1 Bed)", true)
	_add_row(com_btns, "commuter_defer", "[U] Defer for Now", true)
	_add_row(com_btns, "commuter_route", "[I] Keep Commuter Route", true)

	var job_hdr := Label.new()
	job_hdr.text = "CREW & SETTLED RESIDENTS · CLICK OR PRESS [6–8] TO REASSIGN"
	job_hdr.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	job_hdr.add_theme_font_size_override("font_size", 11)
	col.add_child(job_hdr)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 82)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	var jobs_box := VBoxContainer.new()
	jobs_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jobs_box.add_theme_constant_override("separation", 3)
	scroll.add_child(jobs_box)
	for ji in MAX_JOB_ROWS:
		var key_tag := "[%d]" % (6 + ji) if ji < 3 else "[#%d]" % (ji + 1)
		_add_row(jobs_box, "job:%d" % ji, "%s Empty Crew Berth — Hire Resident above" % key_tag)

	_chapter_lbl = Label.new()
	_chapter_lbl.add_theme_color_override("font_color", Color("#a9d8e6"))
	_chapter_lbl.add_theme_font_size_override("font_size", 11)
	_chapter_lbl.visible = false
	col.add_child(_chapter_lbl)

	_status_lbl = Label.new()
	_status_lbl.text = "Trade goods for Scrip (ONLY source of scrip!), supply Tavern meals, and manage crew."
	_status_lbl.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	_status_lbl.add_theme_font_size_override("font_size", 11)
	col.add_child(_status_lbl)
	hide()

func _add_row(parent: Control, action_id: String, txt: String, expand_h := false) -> void:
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
	btn.pressed.connect(func() -> void: action_chosen.emit(action_id))
	parent.add_child(btn)
	_rows[action_id] = btn

func set_status(msg: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg

func sync_from(save, visitors, bay_builder, clock := -1.0, forecast := {}) -> void:
	if save == null or visitors == null:
		return
	var b_info: Dictionary = visitors.bed_survey(bay_builder)
	var berths: int = int(b_info["accessible_beds"])
	var blocked_b: int = int(b_info["blocked_beds"])
	var hold_txt := " · Hold %d/%d" % [visitors.visitor_trades_done, BayVisitors.VISITOR_HOLD_TRADES] if visitors.visitor_state == "docked" else ""
	var v_lbl := "Docked: %s%s" % [visitors.current_captain_name(), hold_txt] if visitors.visitor_state == "docked" else ("Inbound: %s" % visitors.current_captain_name() if visitors.visitor_state == "approaching" else "Build Fuel Dock or Tavern to summon visitors")
	var bed_warn := " (! %d bed blocked)" % blocked_b if blocked_b > 0 else ""
	_head_lbl.text = "%s  ·  Scrip: %d  ·  Beds: %d/%d%s  ·  %s" % [
		BayVisitors.harbour_display_tier_label(save, bay_builder), save.scrip, save.residents.size(), berths, bed_warn, v_lbl,
	]
	if _milestone_lbl != null:
		_milestone_lbl.text = BayVisitors.next_tier_checklist_text(save, bay_builder)

	var clk_now := clock if clock >= 0.0 else float(save.clock)
	var shift_rem := maxi(0, ceili(float(save.shift_next_clock) - clk_now))
	var fc_lbl := str(forecast.get("label", "Fair skies")) if not forecast.is_empty() else "Fair skies"
	var hh_txt := " · Settled: %d" % (save.settled_households as Array).size() if not (save.settled_households as Array).is_empty() else ""
	_society_lbl.text = "Shift #%d (%d:%02d left)  ·  Fish: %d  ·  Meals: %d  ·  Fuel: %d drums (%d/12)  ·  Streak: %d%s  ·  Sky: %s" % [
		int(save.shift_index), shift_rem / 60, shift_rem % 60,
		int(save.fish_baskets), int(save.tavern_meals), int(save.fuel_drums), int(save.capstan_charges),
		int(save.served_shifts_streak), hh_txt, fc_lbl,
	]

	var live_trades: Array = visitors.active_trades(bay_builder)
	for i in live_trades.size():
		var tr: Dictionary = live_trades[i]
		var tid := str(tr["id"])
		var btn: Button = _rows[tid]
		var can: bool = (visitors.visitor_state == "docked")
		var ins: Dictionary = tr["inputs"]
		for k in ins:
			if int(save.resources.get(k, 0)) < int(ins[k]):
				can = false
		btn.text = "[%d] %s  ->  +%d scrip" % [i + 1, str(tr["label"]), int(tr["scrip"])]
		btn.add_theme_stylebox_override("normal", _plate_ok if can else _plate_off)
		btn.add_theme_color_override("font_color", Palette.PARCHMENT if can else Palette.PARCHMENT_DIM)

	var bp_owned: bool = ("tavern_hall" in save.unlocked_blueprints) and ("crew_bunkhouse" in save.unlocked_blueprints)
	var bp_btn: Button = _rows["bp_tier2_social"]
	if not bp_owned:
		bp_btn.text = "[4] Blueprint: Slipway Tavern & Crew Bunkhouse — 15 scrip"
		var can_bp: bool = int(save.scrip) >= 15
		bp_btn.add_theme_stylebox_override("normal", _plate_ok if can_bp else _plate_off)
	else:
		var next_bp := next_regional_blueprint_guide(save)
		if next_bp.is_empty():
			bp_btn.text = "[4] Blueprint: Slipway Tavern & Crew Bunkhouse — OWNED ✓ (All Regional Plans Unlocked)"
			bp_btn.add_theme_stylebox_override("normal", _plate_off)
		else:
			bp_btn.text = "[4] Tavern/Bunkhouse OWNED ✓ · Next Plans: %s -> %s (%d scrip · Pin Compass)" % [str(next_bp["name"]), str(next_bp["vendor"]), int(next_bp["scrip"])]
			bp_btn.add_theme_stylebox_override("normal", _plate_warn)

	var crew_btn: Button = _rows["hire_crew"]
	var nxt: Dictionary = visitors.next_available_recruit(save)
	if nxt.is_empty():
		crew_btn.text = "[5] Specialist Roster Full (All hired ✓)"
		crew_btn.add_theme_stylebox_override("normal", _plate_off)
	else:
		var has_berth: bool = save.residents.size() < berths
		var price := int(nxt["cost_scrip"])
		var requirement := "%d scrip" % price if has_berth else ("Repair bunk walkway or build Bunkhouse" if blocked_b > 0 else "Build a Crew Bunkhouse for more berths")
		crew_btn.text = "[5] Hire %s · %s · %s" % [str(nxt["name"]), str(nxt["role"]), requirement]
		var can_h: bool = int(save.scrip) >= price and has_berth
		crew_btn.add_theme_stylebox_override("normal", _plate_ok if can_h else _plate_off)

	# Fish Seller & Kitchen row
	var fish_docked: bool = (visitors.fish_seller_state == "docked") and int(save.fish_seller_stock) > 0
	var f_wait := maxi(1, ceili(maxf(0.0, float(save.fish_seller_next_clock) - clk_now)))
	var b_scrip: Button = _rows["buy_fish_scrip"]
	var b_wood: Button = _rows["barter_fish_wood"]
	var b_cook: Button = _rows["cook_meals"]
	if fish_docked:
		b_scrip.text = "[9] Buy Fish (6 scrip · %d left)" % int(save.fish_seller_stock)
		b_wood.text = "[0] Barter Fish (2 Wood · %d left)" % int(save.fish_seller_stock)
	elif bool((save.reef_circuit as Dictionary).get("missed_delivery", false)):
		b_scrip.text = "[9] Fish Skiff HELD (Crosswind · Run Skiff to Atoll)"
		b_wood.text = "[0] Fish Skiff HELD (Crosswind · Run Skiff to Atoll)"
	elif int((save.reef_circuit as Dictionary).get("atoll_baskets", 0)) <= 0:
		b_scrip.text = "[9] Atoll Reef Racks Empty (next catch on shift)"
		b_wood.text = "[0] Atoll Reef Racks Empty (next catch on shift)"
	else:
		b_scrip.text = "[9] Fish Skiff away (~%ds)" % f_wait
		b_wood.text = "[0] Fish Skiff away (~%ds)" % f_wait
	var can_fs: bool = fish_docked and int(save.scrip) >= BayVisitors.FISH_BASKET_SCRIP
	var can_fw: bool = fish_docked and int(save.resources.get("driftwood", 0)) >= BayVisitors.FISH_BASKET_WOOD
	b_scrip.add_theme_stylebox_override("normal", _plate_ok if can_fs else _plate_off)
	b_wood.add_theme_stylebox_override("normal", _plate_ok if can_fw else _plate_off)
	var has_tav: bool = visitors.has_reachable_tavern(bay_builder)
	var can_cook: bool = has_tav and int(save.fish_baskets) >= 1 and int(save.tavern_meals) <= 28
	b_cook.text = "[O] Cook 4 Meals (1 Fish)" if has_tav else "[O] Build Tavern to Cook"
	b_cook.add_theme_stylebox_override("normal", _plate_ok if can_cook else _plate_off)
	var b_fuel: Button = _rows["barter_fuel_wood"]
	var can_fuel: bool = (visitors.visitor_state == "docked") and int(save.resources.get("driftwood", 0)) >= BayVisitors.FUEL_BARTER_WOOD
	b_fuel.text = "[P] Barter Fuel (2 Wood)" if visitors.visitor_state == "docked" else "[P] Wait for Trader"
	b_fuel.add_theme_stylebox_override("normal", _plate_ok if can_fuel else _plate_off)

	# Commuter settlement consent panel
	var pc: Dictionary = save.pending_commuter
	_commuter_box.visible = not pc.is_empty()
	if not pc.is_empty():
		var pst := str(pc.get("status", "offered"))
		var pnm := str(pc.get("name", "Commuter"))
		var prole := str(pc.get("role", ""))
		if pst == "offered":
			_commuter_lbl.text = "SETTLEMENT REQUEST · %s (%s) asks to settle in an accessible spare bunk!" % [pnm, prole]
		elif pst == "deferred":
			_commuter_lbl.text = "DEFERRED · %s (%s) is still sailing the reef — invite any time or wait for next shift." % [pnm, prole]
		else:
			_commuter_lbl.text = "COMMUTER ROUTE · %s (%s) works relief visits without claiming a bunk (Accept anytime)." % [pnm, prole]
		var can_acc: bool = save.residents.size() < berths and int(save.missed_shifts_streak) < 2
		(_rows["commuter_accept"] as Button).add_theme_stylebox_override("normal", _plate_warn if can_acc else _plate_off)

	# Dynamic crew & settled resident rows (supports >3!)
	var show_rows := maxi(3, mini(MAX_JOB_ROWS, save.residents.size() + 1))
	for ji in MAX_JOB_ROWS:
		var jb: Button = _rows["job:%d" % ji]
		jb.visible = (ji < show_rows)
		var key_tag := "[%d]" % (6 + ji) if ji < 3 else "[#%d]" % (ji + 1)
		if ji < save.residents.size():
			var r: Dictionary = save.residents[ji]
			var jid := BayVisitors.resident_job(r)
			var jlbl := str(BayVisitors.CREW_JOB_LABELS.get(jid, jid))
			var cst: Dictionary = visitors.crew_status_summary(ji)
			var umsg := str(cst.get("unreachable_msg", ""))
			var task_txt := str(cst.get("task", ""))
			var cause := str(r.get("shift_cause", ""))
			var settled_tag := " ★Settled" if bool(r.get("settled", false)) else ""
			if not umsg.is_empty():
				jb.text = "%s %s%s  ·  %s  ·  WARN: %s" % [key_tag, str(r["name"]), settled_tag, jlbl, umsg]
				jb.add_theme_stylebox_override("normal", _plate_off)
				jb.add_theme_color_override("font_color", Color("#ffae52"))
			elif bool(r.get("short_shift", false)) and not cause.is_empty():
				jb.text = "%s %s%s  ·  %s  ·  SHORT SHIFT: %s" % [key_tag, str(r["name"]), settled_tag, jlbl, cause]
				jb.add_theme_stylebox_override("normal", _plate_warn)
				jb.add_theme_color_override("font_color", Color("#ffd088"))
			else:
				var extra := "  [%s]" % task_txt if not task_txt.is_empty() else ""
				jb.text = "%s %s%s  ·  %s%s" % [key_tag, str(r["name"]), settled_tag, jlbl, extra]
				jb.add_theme_stylebox_override("normal", _plate_ok)
				jb.add_theme_color_override("font_color", Palette.PARCHMENT)
		else:
			jb.text = "%s Open Crew Berth (%d/%d accessible filled)" % [key_tag, save.residents.size(), berths]
			jb.add_theme_stylebox_override("normal", _plate_off)
			jb.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)

	# Maren's Chapter note ('The dry hook')
	var dh: Dictionary = save.chapters.get("dry_hook", {})
	var dh_st := str(dh.get("state", "unseen"))
	_chapter_lbl.visible = (dh_st != "unseen")
	if dh_st == "active":
		_chapter_lbl.text = "MAREN · The dry hook: Move cargo in rain via Covered Pier beside a davit/line OR Cliff Hoist (ignorable)."
		_chapter_lbl.add_theme_color_override("font_color", Color("#ffe09c"))
	elif dh_st == "complete":
		var m_txt := "Covered Pier" if str(dh.get("method", "")) == "covered_davit" else "Cliff Hoist"
		_chapter_lbl.text = "MAREN · The dry hook COMPLETE (%s) — Dry Passenger Stop built on Old Wharf." % m_txt
		_chapter_lbl.add_theme_color_override("font_color", Color("#8ff0c8"))

static func next_regional_blueprint_guide(save) -> Dictionary:
	if save == null:
		return {}
	var ub: Array = save.unlocked_blueprints
	if not ("hangar_slip" in ub):
		return {"hub_id": "wrens", "kit_id": "hangar_slip", "name": "Twin Seaplane Hangar", "vendor": "Wren's Grotto", "scrip": 20, "alt": " or Port Orlov 22 scrip"}
	if not ("warehouse_depot" in ub):
		return {"hub_id": "jacks", "kit_id": "warehouse_depot", "name": "Timber Warehouse", "vendor": "Barnacle Jack's Yard", "scrip": 18, "alt": ""}
	if not ("market_hall" in ub):
		return {"hub_id": "orlov", "kit_id": "market_hall", "name": "Trading Market Hall", "vendor": "Port Orlov Citadel", "scrip": 22, "alt": ""}
	if not ("airship_mast" in ub):
		return {"hub_id": "kiln", "kit_id": "airship_mast", "name": "Airship Sky Mast", "vendor": "Kiln Bay Furnace Slip", "scrip": 24, "alt": ""}
	if not ("outpost_beacon" in ub):
		return {"hub_id": "blackwater", "kit_id": "outpost_beacon", "name": "Outpost Signal Mast", "vendor": "Blackwater Smuggler Cave", "scrip": 20, "alt": ""}
	return {}
