extends PanelContainer
## Stitch Maritime Ledger Redesign · Two-Column Dark-Iron, Walnut & Burnished Brass Modal
## for Visiting Seaplane Trades, Regional Blueprints, Tavern Galley, Commuter Consent & Crew Assignments.

signal action_chosen(code: String)
signal close_requested()

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")

const MAX_JOB_ROWS := 6

var _head_lbl: Label
var _tier_badge_lbl: Label
var _scrip_badge_lbl: Label
var _trader_badge_lbl: Label
var _berths_badge_lbl: Label
var _galley_stock_lbl: Label
var _next_bp_sub_lbl: Label
var _society_lbl: Label
var _milestone_lbl: Label
var _chapter_lbl: Label
var _status_lbl: Label
var _commuter_box: PanelContainer
var _commuter_lbl: Label
var _rows: Dictionary = {}
var _row_views: Dictionary = {}
var _plate_ok: StyleBoxFlat
var _plate_off: StyleBoxFlat
var _plate_hover: StyleBoxFlat
var _plate_warn: StyleBoxFlat
var _key_on: StyleBoxFlat
var _key_off: StyleBoxFlat

func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -500
	offset_right = 500
	offset_top = -282
	offset_bottom = 302
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 10, 8, true))

	_plate_ok = UiCraft.make_card_plate_style("ready", 10, 6)
	_plate_off = UiCraft.make_card_plate_style("neutral", 10, 6)
	_plate_hover = UiCraft.make_card_plate_style("hover", 10, 6)
	_plate_warn = UiCraft.make_card_plate_style("selected", 10, 6)
	_key_on = UiCraft.make_keycap_style(false, false)
	_key_off = UiCraft.make_keycap_style(false, true)

	var root_col := VBoxContainer.new()
	root_col.add_theme_constant_override("separation", 6)
	add_child(root_col)

	# 1. WALNUT & BRASS HEADER BAND (Stitch Port Board Header)
	var header_band := PanelContainer.new()
	header_band.add_theme_stylebox_override("panel", UiCraft.make_walnut_band_style(true, 14, 8))
	root_col.add_child(header_band)

	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 12)
	header_band.add_child(head_row)

	var title_stack := VBoxContainer.new()
	title_stack.add_theme_constant_override("separation", 4)
	title_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_row.add_child(title_stack)

	var title := Label.new()
	title.text = "⚓  FIRST LIGHT BAY — VISITOR, BLUEPRINT & CREW LEDGER"
	title.add_theme_color_override("font_color", Palette.PARCHMENT)
	title.add_theme_font_size_override("font_size", 15)
	title_stack.add_child(title)

	var stepper_row := HBoxContainer.new()
	stepper_row.add_theme_constant_override("separation", 8)
	title_stack.add_child(stepper_row)

	var tier_pill := PanelContainer.new()
	tier_pill.add_theme_stylebox_override("panel", UiCraft.make_tag_badge_style(Color("#1c2128", 0.96), Palette.BRASS, 8, 2))
	stepper_row.add_child(tier_pill)
	_tier_badge_lbl = Label.new()
	_tier_badge_lbl.text = "Tier 0 · Derelict Cove"
	_tier_badge_lbl.add_theme_color_override("font_color", Palette.VERDIGRIS)
	_tier_badge_lbl.add_theme_font_size_override("font_size", 11)
	tier_pill.add_child(_tier_badge_lbl)

	var arrow_lbl := Label.new()
	arrow_lbl.text = "→"
	arrow_lbl.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	arrow_lbl.add_theme_font_size_override("font_size", 12)
	stepper_row.add_child(arrow_lbl)

	_milestone_lbl = Label.new()
	_milestone_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_milestone_lbl.clip_text = true
	_milestone_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_milestone_lbl.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	_milestone_lbl.add_theme_font_size_override("font_size", 11)
	stepper_row.add_child(_milestone_lbl)

	var right_head := HBoxContainer.new()
	right_head.add_theme_constant_override("separation", 8)
	right_head.alignment = BoxContainer.ALIGNMENT_END
	head_row.add_child(right_head)

	var scrip_well := PanelContainer.new()
	scrip_well.add_theme_stylebox_override("panel", UiCraft.make_tag_badge_style(Color("#0c1015", 0.96), Palette.BRASS_BRIGHT, 10, 4))
	right_head.add_child(scrip_well)
	_scrip_badge_lbl = Label.new()
	_scrip_badge_lbl.text = "● 0 SCRIP"
	_scrip_badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_scrip_badge_lbl.add_theme_color_override("font_color", Palette.AMBER_GLOW)
	_scrip_badge_lbl.add_theme_font_size_override("font_size", 12)
	scrip_well.add_child(_scrip_badge_lbl)

	var close_b := Button.new()
	close_b.text = "[T] Close"
	close_b.focus_mode = Control.FOCUS_NONE
	close_b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_b.add_theme_font_size_override("font_size", 11)
	close_b.add_theme_color_override("font_color", Palette.PARCHMENT)
	close_b.add_theme_color_override("font_hover_color", Palette.BRASS_BRIGHT)
	close_b.add_theme_stylebox_override("normal", UiCraft.make_card_plate_style("neutral", 10, 4))
	close_b.add_theme_stylebox_override("hover", _plate_hover)
	close_b.pressed.connect(func() -> void: close_requested.emit())
	right_head.add_child(close_b)

	# Compact Shift & Telemetry Strip
	var tele_strip := PanelContainer.new()
	tele_strip.add_theme_stylebox_override("panel", UiCraft.make_tag_badge_style(Color("#12161c", 0.94), Palette.BRASS_DIM, 10, 3))
	root_col.add_child(tele_strip)
	var tele_row := HBoxContainer.new()
	tele_row.add_theme_constant_override("separation", 12)
	tele_strip.add_child(tele_row)

	_head_lbl = Label.new()
	_head_lbl.visible = false
	tele_row.add_child(_head_lbl)

	_society_lbl = Label.new()
	_society_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_society_lbl.clip_text = true
	_society_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_society_lbl.add_theme_color_override("font_color", Palette.SAND_GOLD)
	_society_lbl.add_theme_font_size_override("font_size", 11)
	tele_row.add_child(_society_lbl)

	# 2. TWO-COLUMN STITCH RECESSED LEDGER BODY
	var body_cols := HBoxContainer.new()
	body_cols.add_theme_constant_override("separation", 12)
	body_cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_col.add_child(body_cols)

	# --- LEFT COLUMN: DOCKED TRADER & REGIONAL BLUEPRINTS ---
	var left_well := PanelContainer.new()
	left_well.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_well.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_well.size_flags_stretch_ratio = 1.0
	left_well.add_theme_stylebox_override("panel", UiCraft.make_recessed_style(12, 10, Palette.BRASS_DIM))
	body_cols.add_child(left_well)

	var left_col := VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 6)
	left_well.add_child(left_col)

	var left_hdr := HBoxContainer.new()
	left_col.add_child(left_hdr)
	var left_kicker := Label.new()
	left_kicker.text = "⛵  DOCKED TRADER & COMMODITIES"
	left_kicker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_kicker.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	left_kicker.add_theme_font_size_override("font_size", 11)
	left_hdr.add_child(left_kicker)

	_trader_badge_lbl = Label.new()
	_trader_badge_lbl.text = "Waiting for Trader"
	_trader_badge_lbl.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	_trader_badge_lbl.add_theme_font_size_override("font_size", 11)
	left_hdr.add_child(_trader_badge_lbl)

	var sep_l := ColorRect.new()
	sep_l.color = Color(Palette.BRASS_DIM, 0.55)
	sep_l.custom_minimum_size.y = 1
	left_col.add_child(sep_l)

	for i in BayVisitors.TRADES.size():
		var tr: Dictionary = BayVisitors.TRADES[i]
		_add_stitch_row(left_col, str(tr["id"]), str(i + 1), str(tr["label"]), "Sell +%d scrip" % int(tr["scrip"]), "[%d] %s  ->  +%d scrip" % [i + 1, str(tr["label"]), int(tr["scrip"])])
	_add_stitch_row(left_col, "barter_fuel_wood", "P", "Barter Sealed Fuel Drum", "2 Wood", "[P] Barter Fuel Drum (2 Wood)")

	var left_spacer := Control.new()
	left_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(left_spacer)

	# Highlighted Walnut "NEXT REGIONAL BLUEPRINTS" Card at bottom of Left Column
	var bp_card := PanelContainer.new()
	bp_card.add_theme_stylebox_override("panel", UiCraft.make_card_plate_style("walnut", 10, 8))
	left_col.add_child(bp_card)

	var bp_col := VBoxContainer.new()
	bp_col.add_theme_constant_override("separation", 5)
	bp_card.add_child(bp_col)

	var bp_hdr := HBoxContainer.new()
	bp_col.add_child(bp_hdr)
	var bp_kicker := Label.new()
	bp_kicker.text = "📐  HARBOUR & REGIONAL BLUEPRINTS"
	bp_kicker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bp_kicker.add_theme_color_override("font_color", Palette.SAND_GOLD)
	bp_kicker.add_theme_font_size_override("font_size", 10)
	bp_hdr.add_child(bp_kicker)

	_add_stitch_row(bp_col, "bp_tier2_social", "4", "Slipway Tavern & Crew Bunkhouse", "15 scrip", "[4] Buy Tavern & Bunkhouse Blueprint (15 scrip)")

	_next_bp_sub_lbl = Label.new()
	_next_bp_sub_lbl.clip_text = true
	_next_bp_sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_next_bp_sub_lbl.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	_next_bp_sub_lbl.add_theme_font_size_override("font_size", 10)
	bp_col.add_child(_next_bp_sub_lbl)

	# --- RIGHT COLUMN: HARBOUR RESIDENTS, CREW & GALLEY ---
	var right_well := PanelContainer.new()
	right_well.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_well.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_well.size_flags_stretch_ratio = 1.08
	right_well.add_theme_stylebox_override("panel", UiCraft.make_recessed_style(12, 10, Palette.BRASS_DIM))
	body_cols.add_child(right_well)

	var right_col := VBoxContainer.new()
	right_col.add_theme_constant_override("separation", 6)
	right_well.add_child(right_col)

	var right_hdr := HBoxContainer.new()
	right_col.add_child(right_hdr)
	var right_kicker := Label.new()
	right_kicker.text = "👥  HARBOUR RESIDENTS & CREW ASSIGNMENTS"
	right_kicker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_kicker.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	right_kicker.add_theme_font_size_override("font_size", 11)
	right_hdr.add_child(right_kicker)

	_berths_badge_lbl = Label.new()
	_berths_badge_lbl.text = "0 / 1 Berths"
	_berths_badge_lbl.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	_berths_badge_lbl.add_theme_font_size_override("font_size", 11)
	right_hdr.add_child(_berths_badge_lbl)

	var sep_r := ColorRect.new()
	sep_r.color = Color(Palette.BRASS_DIM, 0.55)
	sep_r.custom_minimum_size.y = 1
	right_col.add_child(sep_r)

	_add_stitch_row(right_col, "hire_crew", "5", "Recruit Resident Harbour Specialist", "20 scrip", "[5] Recruit Resident Harbour Specialist (20 scrip)")

	# Commuter Settlement Consent Box (shown when offer/route active)
	_commuter_box = PanelContainer.new()
	_commuter_box.add_theme_stylebox_override("panel", UiCraft.make_card_plate_style("walnut", 8, 6))
	_commuter_box.visible = false
	right_col.add_child(_commuter_box)
	var com_col := VBoxContainer.new()
	com_col.add_theme_constant_override("separation", 4)
	_commuter_box.add_child(com_col)
	_commuter_lbl = Label.new()
	_commuter_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_commuter_lbl.add_theme_color_override("font_color", Color("#ffe09c"))
	_commuter_lbl.add_theme_font_size_override("font_size", 10)
	com_col.add_child(_commuter_lbl)
	var com_btns := HBoxContainer.new()
	com_btns.add_theme_constant_override("separation", 4)
	com_col.add_child(com_btns)
	_add_compact_btn(com_btns, "commuter_accept", "[Y] Settle (1 Bed)")
	_add_compact_btn(com_btns, "commuter_defer", "[U] Defer")
	_add_compact_btn(com_btns, "commuter_route", "[I] Commuter Route")

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 96)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_col.add_child(scroll)
	var jobs_box := VBoxContainer.new()
	jobs_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jobs_box.add_theme_constant_override("separation", 4)
	scroll.add_child(jobs_box)
	for ji in MAX_JOB_ROWS:
		var key_d := str(6 + ji) if ji < 3 else "#%d" % (ji + 1)
		_add_stitch_row(jobs_box, "job:%d" % ji, key_d, "Open Crew Berth", "CYCLE ROLE", "[%s] Open Crew Berth" % key_d)

	# Bottom Galley Provisions Plate inside Right Column
	var galley_card := PanelContainer.new()
	galley_card.add_theme_stylebox_override("panel", UiCraft.make_card_plate_style("neutral", 9, 6))
	right_col.add_child(galley_card)
	var galley_col := VBoxContainer.new()
	galley_col.add_theme_constant_override("separation", 5)
	galley_card.add_child(galley_col)

	var galley_hdr := HBoxContainer.new()
	galley_col.add_child(galley_hdr)
	var galley_kicker := Label.new()
	galley_kicker.text = "🍲  GALLEY PROVISIONS (1 FISH -> 4 MEALS)"
	galley_kicker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	galley_kicker.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	galley_kicker.add_theme_font_size_override("font_size", 10)
	galley_hdr.add_child(galley_kicker)

	_galley_stock_lbl = Label.new()
	_galley_stock_lbl.text = "Stocked: 0 Fish · 0 Hot Meals"
	_galley_stock_lbl.add_theme_color_override("font_color", Palette.VERDIGRIS)
	_galley_stock_lbl.add_theme_font_size_override("font_size", 10)
	galley_hdr.add_child(_galley_stock_lbl)

	var prov_row := HBoxContainer.new()
	prov_row.add_theme_constant_override("separation", 5)
	galley_col.add_child(prov_row)
	_add_compact_btn(prov_row, "buy_fish_scrip", "[9] Buy Fish (6 scrip)")
	_add_compact_btn(prov_row, "barter_fish_wood", "[0] Fish (2 Wood)")
	_add_compact_btn(prov_row, "cook_meals", "[O] Cook 4 Meals")

	_chapter_lbl = Label.new()
	_chapter_lbl.clip_text = true
	_chapter_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_chapter_lbl.add_theme_color_override("font_color", Color("#a9d8e6"))
	_chapter_lbl.add_theme_font_size_override("font_size", 10)
	_chapter_lbl.visible = false
	right_col.add_child(_chapter_lbl)

	# 3. WALNUT & BRASS FOOTER BAND
	var footer_band := PanelContainer.new()
	footer_band.add_theme_stylebox_override("panel", UiCraft.make_walnut_band_style(false, 14, 6))
	root_col.add_child(footer_band)

	_status_lbl = Label.new()
	_status_lbl.text = "[1–3] Trade Goods · [4] Blueprint / Pin Compass · [5] Hire Crew · [6–8] Cycle Crew Role · [9/0/O] Galley · [T / Esc] Close"
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.clip_text = true
	_status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_lbl.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	_status_lbl.add_theme_font_size_override("font_size", 11)
	footer_band.add_child(_status_lbl)
	hide()

func _add_stitch_row(parent: Control, action_id: String, key_str: String, main_txt: String, right_txt: String, plain_text: String) -> void:
	var btn := Button.new()
	btn.text = plain_text
	btn.custom_minimum_size = Vector2(0, 34)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.clip_text = true
	btn.add_theme_font_size_override("font_size", 1)
	btn.add_theme_color_override("font_color", Color(0, 0, 0, 0))
	btn.add_theme_color_override("font_hover_color", Color(0, 0, 0, 0))
	btn.add_theme_color_override("font_pressed_color", Color(0, 0, 0, 0))
	btn.add_theme_stylebox_override("normal", _plate_off)
	btn.add_theme_stylebox_override("hover", _plate_hover)
	btn.add_theme_stylebox_override("pressed", _plate_warn)
	btn.pressed.connect(func() -> void: action_chosen.emit(action_id))
	parent.add_child(btn)

	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 8)
	m.add_theme_constant_override("margin_right", 8)
	m.add_theme_constant_override("margin_top", 4)
	m.add_theme_constant_override("margin_bottom", 5)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(m)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(row)

	var key_box := PanelContainer.new()
	key_box.add_theme_stylebox_override("panel", _key_on)
	key_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(key_box)

	var key_lbl := Label.new()
	key_lbl.text = key_str
	key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key_lbl.add_theme_color_override("font_color", Palette.AMBER_GLOW)
	key_lbl.add_theme_font_size_override("font_size", 11)
	key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_box.add_child(key_lbl)

	var main_lbl := Label.new()
	main_lbl.text = main_txt
	main_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	main_lbl.clip_text = true
	main_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	main_lbl.add_theme_color_override("font_color", Palette.PARCHMENT)
	main_lbl.add_theme_font_size_override("font_size", 12)
	main_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(main_lbl)

	var tag_lbl := Label.new()
	tag_lbl.text = right_txt
	tag_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tag_lbl.add_theme_color_override("font_color", Palette.VERDIGRIS)
	tag_lbl.add_theme_font_size_override("font_size", 11)
	tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(tag_lbl)

	_rows[action_id] = btn
	_row_views[action_id] = {"key_box": key_box, "key_lbl": key_lbl, "main": main_lbl, "tag": tag_lbl}

func _add_compact_btn(parent: Control, action_id: String, txt: String) -> void:
	var btn := Button.new()
	btn.text = txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.add_theme_font_size_override("font_size", 10)
	btn.add_theme_color_override("font_color", Palette.PARCHMENT)
	btn.add_theme_color_override("font_hover_color", Palette.BRASS_BRIGHT)
	btn.add_theme_stylebox_override("normal", _plate_off)
	btn.add_theme_stylebox_override("hover", _plate_hover)
	btn.pressed.connect(func() -> void: action_chosen.emit(action_id))
	parent.add_child(btn)
	_rows[action_id] = btn

func _update_stitch_row(action_id: String, plain_text: String, main_txt: String, tag_txt: String, plate: StyleBoxFlat, main_col: Color, tag_col: Color, active_key := true) -> void:
	var btn: Button = _rows.get(action_id)
	if btn == null:
		return
	btn.text = plain_text
	btn.tooltip_text = plain_text
	btn.add_theme_stylebox_override("normal", plate)
	var vw: Dictionary = _row_views.get(action_id, {})
	if not vw.is_empty():
		(vw["main"] as Label).text = main_txt
		(vw["main"] as Label).add_theme_color_override("font_color", main_col)
		(vw["tag"] as Label).text = tag_txt
		(vw["tag"] as Label).add_theme_color_override("font_color", tag_col)
		(vw["key_box"] as PanelContainer).add_theme_stylebox_override("panel", _key_on if active_key else _key_off)
		(vw["key_lbl"] as Label).add_theme_color_override("font_color", Palette.AMBER_GLOW if active_key else Palette.PARCHMENT_DIM)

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
	var v_lbl := "%s%s" % [visitors.current_captain_name(), hold_txt] if visitors.visitor_state == "docked" else ("Inbound: %s" % visitors.current_captain_name() if visitors.visitor_state == "approaching" else "Build Fuel Dock / Tavern")
	var bed_warn := " (! %d blocked)" % blocked_b if blocked_b > 0 else ""
	var tier_lbl := BayVisitors.harbour_display_tier_label(save, bay_builder)
	_head_lbl.text = "%s  ·  Scrip: %d  ·  Beds: %d/%d%s  ·  %s" % [
		tier_lbl, save.scrip, save.residents.size(), berths, bed_warn, v_lbl,
	]
	if _tier_badge_lbl != null:
		_tier_badge_lbl.text = tier_lbl
	if _scrip_badge_lbl != null:
		_scrip_badge_lbl.text = "● %d SCRIP" % int(save.scrip)
	if _trader_badge_lbl != null:
		_trader_badge_lbl.text = v_lbl
		_trader_badge_lbl.add_theme_color_override("font_color", Palette.VERDIGRIS if visitors.visitor_state == "docked" else Palette.PARCHMENT_DIM)
	if _berths_badge_lbl != null:
		_berths_badge_lbl.text = "%d / %d Berths%s" % [save.residents.size(), berths, bed_warn]
		_berths_badge_lbl.add_theme_color_override("font_color", Palette.AMBER_GLOW if blocked_b > 0 else Palette.PARCHMENT_DIM)
	if _galley_stock_lbl != null:
		_galley_stock_lbl.text = "Stocked: %d Fish · %d Hot Meals" % [int(save.fish_baskets), int(save.tavern_meals)]
	if _milestone_lbl != null:
		_milestone_lbl.text = BayVisitors.next_tier_checklist_text(save, bay_builder)

	var clk_now := clock if clock >= 0.0 else float(save.clock)
	var shift_rem := maxi(0, ceili(float(save.shift_next_clock) - clk_now))
	var fc_lbl := str(forecast.get("label", "Fair skies")) if not forecast.is_empty() else "Fair skies"
	var hh_txt := " · Settled: %d" % (save.settled_households as Array).size() if not (save.settled_households as Array).is_empty() else ""
	_society_lbl.text = "Shift #%d (%d:%02d left)  ·  Fuel: %d drums (Capstan %d/12)  ·  Served Streak: %d%s  ·  Sky: %s" % [
		int(save.shift_index), shift_rem / 60, shift_rem % 60,
		int(save.fuel_drums), int(save.capstan_charges),
		int(save.served_shifts_streak), hh_txt, fc_lbl,
	]

	var live_trades: Array = visitors.active_trades(bay_builder)
	for i in live_trades.size():
		var tr: Dictionary = live_trades[i]
		var tid := str(tr["id"])
		var can: bool = (visitors.visitor_state == "docked")
		var ins: Dictionary = tr["inputs"]
		for k in ins:
			if int(save.resources.get(k, 0)) < int(ins[k]):
				can = false
		var plain_t := "[%d] %s  ->  +%d scrip" % [i + 1, str(tr["label"]), int(tr["scrip"])]
		var tag_t := "Sell +%d scrip" % int(tr["scrip"])
		_update_stitch_row(tid, plain_t, str(tr["label"]), tag_t, _plate_ok if can else _plate_off, Palette.PARCHMENT if can else Palette.PARCHMENT_DIM, Palette.VERDIGRIS if can else Palette.BRASS_DIM, can)

	var can_fuel: bool = (visitors.visitor_state == "docked") and int(save.resources.get("driftwood", 0)) >= BayVisitors.FUEL_BARTER_WOOD
	var fuel_plain := "[P] Barter Fuel (2 Wood)" if visitors.visitor_state == "docked" else "[P] Wait for Trader"
	_update_stitch_row("barter_fuel_wood", fuel_plain, "Sealed Fuel Drum (Trader Barter)" if visitors.visitor_state == "docked" else "Sealed Fuel Drum (Wait for Trader)", "2 Wood -> +1 Drum", _plate_ok if can_fuel else _plate_off, Palette.PARCHMENT if can_fuel else Palette.PARCHMENT_DIM, Palette.AMBER_GLOW if can_fuel else Palette.BRASS_DIM, can_fuel)

	var bp_owned: bool = ("tavern_hall" in save.unlocked_blueprints) and ("crew_bunkhouse" in save.unlocked_blueprints)
	if not bp_owned:
		var can_bp: bool = int(save.scrip) >= 15
		_update_stitch_row("bp_tier2_social", "[4] Blueprint: Slipway Tavern & Crew Bunkhouse — 15 scrip", "Slipway Tavern & Crew Bunkhouse", "Buy · 15 scrip", _plate_ok if can_bp else _plate_off, Palette.PARCHMENT, Palette.AMBER_GLOW if can_bp else Palette.PARCHMENT_DIM, can_bp)
		if _next_bp_sub_lbl != null:
			_next_bp_sub_lbl.text = "Unlocks Tier 2 Seaplane Wharf · Next regional vendor: Wren's Grotto (Twin Seaplane Hangar · 20 scrip)"
	else:
		var next_bp := next_regional_blueprint_guide(save)
		if next_bp.is_empty():
			_update_stitch_row("bp_tier2_social", "[4] Blueprint: Slipway Tavern & Crew Bunkhouse — OWNED ✓ (All Regional Plans Unlocked)", "All Regional Harbour Plans Unlocked ✓", "COMPLETE", _plate_off, Palette.VERDIGRIS, Palette.VERDIGRIS, false)
			if _next_bp_sub_lbl != null:
				_next_bp_sub_lbl.text = "Tavern, Bunkhouse, Warehouse, Twin Hangar, Market Hall, Outpost & Sky Mast plans owned."
		else:
			var bp_plain := "[4] Tavern/Bunkhouse OWNED ✓ · Next Plans: %s -> %s (%d scrip · Pin Compass)" % [str(next_bp["name"]), str(next_bp["vendor"]), int(next_bp["scrip"])]
			var bp_main := "%s  ·  %s (%d scrip)" % [str(next_bp["name"]), str(next_bp["vendor"]), int(next_bp["scrip"])]
			_update_stitch_row("bp_tier2_social", bp_plain, bp_main, "Pin Compass", _plate_warn, Palette.PARCHMENT, Palette.AMBER_GLOW, true)
			if _next_bp_sub_lbl != null:
				_next_bp_sub_lbl.text = "Tavern & Bunkhouse OWNED ✓%s" % ((" · Alt: " + str(next_bp["alt"]).strip_edges()) if not str(next_bp.get("alt", "")).is_empty() else " · Click [4] to pin bearing on Compass (0 scrip)")

	var nxt: Dictionary = visitors.next_available_recruit(save)
	if nxt.is_empty():
		_update_stitch_row("hire_crew", "[5] Specialist Roster Full (All hired ✓)", "Specialist Roster Full", "ALL HIRED ✓", _plate_off, Palette.PARCHMENT_DIM, Palette.VERDIGRIS, false)
	else:
		var has_berth: bool = save.residents.size() < berths
		var price := int(nxt["cost_scrip"])
		var requirement := "%d scrip" % price if has_berth else ("Repair bunk walkway" if blocked_b > 0 else "Need Bunkhouse")
		var h_plain := "[5] Hire %s · %s · %s" % [str(nxt["name"]), str(nxt["role"]), requirement]
		var can_h: bool = int(save.scrip) >= price and has_berth
		_update_stitch_row("hire_crew", h_plain, "%s  ·  %s" % [str(nxt["name"]), str(nxt["role"])], ("Hire · %d scrip" % price) if has_berth else requirement, _plate_ok if can_h else _plate_off, Palette.PARCHMENT if can_h else Palette.PARCHMENT_DIM, Palette.AMBER_GLOW if can_h else Palette.CRIMSON.lightened(0.22), can_h)

	# Fish Seller & Kitchen row
	var fish_docked: bool = (visitors.fish_seller_state == "docked") and int(save.fish_seller_stock) > 0
	var f_wait := maxi(1, ceili(maxf(0.0, float(save.fish_seller_next_clock) - clk_now)))
	var b_scrip: Button = _rows["buy_fish_scrip"]
	var b_wood: Button = _rows["barter_fish_wood"]
	var b_cook: Button = _rows["cook_meals"]
	if fish_docked:
		b_scrip.text = "[9] Buy Fish (6 scrip · %d)" % int(save.fish_seller_stock)
		b_wood.text = "[0] Barter Fish (2 Wood)"
	elif bool((save.reef_circuit as Dictionary).get("missed_delivery", false)):
		b_scrip.text = "[9] Fish Skiff HELD (Atoll)"
		b_wood.text = "[0] Fish Skiff HELD (Atoll)"
	elif int((save.reef_circuit as Dictionary).get("atoll_baskets", 0)) <= 0:
		b_scrip.text = "[9] Atoll Racks Empty"
		b_wood.text = "[0] Atoll Racks Empty"
	else:
		b_scrip.text = "[9] Fish Skiff (~%ds)" % f_wait
		b_wood.text = "[0] Fish Skiff (~%ds)" % f_wait
	var can_fs: bool = fish_docked and int(save.scrip) >= BayVisitors.FISH_BASKET_SCRIP
	var can_fw: bool = fish_docked and int(save.resources.get("driftwood", 0)) >= BayVisitors.FISH_BASKET_WOOD
	b_scrip.add_theme_stylebox_override("normal", _plate_ok if can_fs else _plate_off)
	b_wood.add_theme_stylebox_override("normal", _plate_ok if can_fw else _plate_off)
	var has_tav: bool = visitors.has_reachable_tavern(bay_builder)
	var can_cook: bool = has_tav and int(save.fish_baskets) >= 1 and int(save.tavern_meals) <= 28
	b_cook.text = "[O] Cook 4 Meals (1 Fish)" if has_tav else "[O] Build Tavern to Cook"
	b_cook.add_theme_stylebox_override("normal", _plate_ok if can_cook else _plate_off)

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

	# Dynamic crew & settled resident rows
	var show_rows := maxi(3, mini(MAX_JOB_ROWS, save.residents.size() + 1))
	for ji in MAX_JOB_ROWS:
		var act_id := "job:%d" % ji
		var jb: Button = _rows[act_id]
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
				var p1 := "%s %s%s  ·  %s  ·  WARN: %s" % [key_tag, str(r["name"]), settled_tag, jlbl, umsg]
				_update_stitch_row(act_id, p1, "%s%s  ·  %s (%s)" % [str(r["name"]), settled_tag, jlbl, umsg], "BLOCKED", _plate_off, Color("#ffae52"), Palette.CRIMSON.lightened(0.2), true)
			elif bool(r.get("short_shift", false)) and not cause.is_empty():
				var p2 := "%s %s%s  ·  %s  ·  SHORT SHIFT: %s" % [key_tag, str(r["name"]), settled_tag, jlbl, cause]
				_update_stitch_row(act_id, p2, "%s%s  ·  %s (%s)" % [str(r["name"]), settled_tag, jlbl, cause], "SHORT SHIFT", _plate_warn, Color("#ffd088"), Palette.AMBER_GLOW, true)
			else:
				var extra := "  [%s]" % task_txt if not task_txt.is_empty() else ""
				var p3 := "%s %s%s  ·  %s%s" % [key_tag, str(r["name"]), settled_tag, jlbl, extra]
				_update_stitch_row(act_id, p3, "%s%s  ·  Assigned: %s%s" % [str(r["name"]), settled_tag, jlbl, extra], "ACTIVE", _plate_ok, Palette.PARCHMENT, Palette.VERDIGRIS, true)
		else:
			var p_open := "%s Open Crew Berth (%d/%d accessible filled)" % [key_tag, save.residents.size(), berths]
			_update_stitch_row(act_id, p_open, "Open Crew Berth (%d/%d filled)" % [save.residents.size(), berths], "VACANT", _plate_off, Palette.PARCHMENT_DIM, Palette.BRASS_DIM, false)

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
