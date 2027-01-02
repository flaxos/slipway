extends Control

signal action_requested(key_code: int)
signal ribbon_action_requested(cmd_id: String)
signal build_piece_selected(global_idx: int)
signal build_page_stepped(delta: int)
signal build_category_selected(cat_id: String)
signal build_milestone_selected(kit_id: String)
signal boss_mode_toggled()

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")
const RadioCard = preload("res://game/radio_card.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const SEA_GLASS := Color("#4fad9c")

const BUILD_CATEGORIES := [
	{"id": "all", "label": "All"},
	{"id": "docks", "label": "Docks"},
	{"id": "harbour", "label": "Harbour"},
	{"id": "rigging", "label": "Rig & Lift"},
	{"id": "power", "label": "Power"},
	{"id": "industry", "label": "Industry"},
]

var hud_panel: PanelContainer
var cue: Label
var notice: Label
var hud: Label
var control_hint: Label

var craft_badge: Label
var region_badge: Label
var harbour_badge: Label
var logistics_badge: Label
var raid_badge: Label
var save_alert_badge: Label
var weather_badge: Label
var scrip_badge: Label
var cargo_badge: Label

var compass_panel: PanelContainer
var compass_tape: _CompassTape
var compass_target: Label
var company_ribbon: PanelContainer
var _ribbon_buttons: Dictionary = {}
var _last_ribbon_sig := ""
var _ribbon_pill_on: StyleBoxFlat
var _ribbon_pill_ok: StyleBoxFlat
var _ribbon_pill_lock: StyleBoxFlat
var _cat_pill_on: StyleBoxFlat
var _cat_pill_off: StyleBoxFlat
var engineering_details_open := false
var _eng_toggle_btn: Button

var action_tray: VBoxContainer
var landing_panel: PanelContainer
var landing_label: Label
var coach_panel: PanelContainer
var coach_label: Label
var pills_row: HBoxContainer

var instruments_panel: PanelContainer
var phase_badge: Label
var hull_badge: Label
var speed_value: Label
var alt_value: Label
var vs_value: Label
var speed_dial: _AnalogDial
var alt_dial: _AnalogDial
var step_gauge: _StepGauge
var throttle_bar: _MetricBar
var steam_bar: _MetricBar
var outfit_badge: Label
var weapons_badge: Label
var reticle: _BrassReticle
var _flight_dials_row: HBoxContainer
var _flight_bars_row: HBoxContainer
var _satchel_box: VBoxContainer
var _satchel_row1: Label
var _satchel_row2: Label
var _satchel_hold: Label
var _satchel_on_foot := false

var controls_panel: PanelContainer
var controls_btn: Button
var belt_panel: PanelContainer
var _belt_buttons: Array[Button] = []
var _belt_visible := false
var build_panel: PanelContainer
var _build_status_lbl: Label
var _build_stock_lbl: Label
var _build_inspect_lbl: Label
var _build_buttons: Array[Button] = []
var _build_cat_buttons: Dictionary = {}
var _build_prev_btn: Button
var _build_next_btn: Button
var _build_milestone_btn: Button
var _build_boss_btn: Button
var _milestone_kit_id := ""
var build_category := "all"
var build_cat_page := 0
var _build_slot_indices: Array[int] = []
var _build_visible := false
var radio_card: RadioCard
var cable_spools := 0
var cable_cap := 4
var tow_override_active := false
var tow_override_val := 0.0
var tow_override_label := ""

var _primary_normal: StyleBoxFlat
var _primary_hover: StyleBoxFlat
var _secondary_normal: StyleBoxFlat
var _secondary_hover: StyleBoxFlat
var _build_afford_style: StyleBoxFlat
var _build_locked_style: StyleBoxFlat
var _coach_style: StyleBoxFlat
var _last_pill_sig := ""
var _pulse_time := 0.0
var _primary_btn: Button = null
var _board_open := false
var _lbl_col_cache: Dictionary = {}

func _set_lbl(lbl: Label, txt: String) -> void:
	if lbl != null and lbl.text != txt:
		lbl.text = txt

func _set_lbl_col(lbl: Label, col: Color) -> void:
	if lbl == null:
		return
	var lid := lbl.get_instance_id()
	if _lbl_col_cache.get(lid) != col:
		_lbl_col_cache[lid] = col
		lbl.add_theme_color_override("font_color", col)

func set_cue_text(txt: String) -> void:
	_set_lbl(cue, txt)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_styles()
	_build_top_left()
	_build_compass()
	_build_company_ribbon()
	_build_action_tray()
	_build_instruments()
	_build_controls_footer()
	_build_belt()
	_build_kit_panel()
	reticle = _BrassReticle.new()
	reticle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reticle.visible = false
	add_child(reticle)
	radio_card = RadioCard.new()
	add_child(radio_card)
	hud_panel.visibility_changed.connect(_sync_visibility)
	_sync_visibility()

func _build_styles() -> void:
	# Tactile forged dark-iron & burnished brass hardware plates with directional bevels & drop shadows!
	_primary_normal = UiCraft.make_plate_style(Color("#362619", 0.97), Palette.BRASS_BRIGHT, 16, 7, true, false)
	_primary_hover = UiCraft.make_plate_style(Color("#473321", 0.99), Color("#ffe8ad"), 16, 7, true, false)
	_secondary_normal = UiCraft.make_plate_style(Color("#1d232b", 0.95), Palette.BRASS, 10, 5, false, false)
	_secondary_hover = UiCraft.make_plate_style(Color("#2d3540", 0.98), Palette.BRASS_BRIGHT, 10, 5, false, false)
	_build_afford_style = UiCraft.make_plate_style(Color("#1c3831", 0.96), Palette.VERDIGRIS, 8, 4, false, false)
	_build_locked_style = UiCraft.make_plate_style(Color("#181b20", 0.90), Color("#6d6253"), 8, 4, false, false)
	_ribbon_pill_on = UiCraft.make_plate_style(Color("#382819", 0.98), Palette.LANTERN, 3, 1, true, false)
	_ribbon_pill_ok = UiCraft.make_plate_style(Color("#1d232b", 0.95), Palette.BRASS, 3, 1, false, false)
	_ribbon_pill_lock = UiCraft.make_plate_style(Color("#16191e", 0.88), Color("#5c564c"), 3, 1, false, false)
	_cat_pill_on = UiCraft.make_plate_style(Color("#382819", 0.98), Palette.LANTERN, 6, 2, true, false)
	_cat_pill_off = UiCraft.make_plate_style(Color("#1b2027", 0.94), Palette.BRASS_DIM, 6, 2, false, false)
	_coach_style = UiCraft.make_plate_style(Color("#151a20", 0.92), Palette.BRASS_DIM, 14, 5, true, false)

func _panel_style(bg: Color, border: Color, border_w: int, radius: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s

func _build_top_left() -> void:
	hud_panel = PanelContainer.new()
	hud_panel.position = Vector2(20, 14)
	hud_panel.custom_minimum_size = Vector2(416, 0)
	hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_panel.add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 16, 11, true))
	add_child(hud_panel)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 3)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_panel.add_child(stack)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(top_row)

	var title := Label.new()
	title.text = "SLIPWAY & SPIRE"
	title.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	title.add_theme_font_size_override("font_size", 13)
	top_row.add_child(title)

	craft_badge = Label.new()
	craft_badge.text = "ALBATROSS"
	craft_badge.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	craft_badge.add_theme_font_size_override("font_size", 12)
	craft_badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(craft_badge)

	cargo_badge = Label.new()
	cargo_badge.add_theme_color_override("font_color", Palette.PARCHMENT)
	cargo_badge.add_theme_font_size_override("font_size", 12)
	cargo_badge.visible = false
	top_row.add_child(cargo_badge)

	scrip_badge = Label.new()
	scrip_badge.text = "0 scrip"
	scrip_badge.add_theme_color_override("font_color", Palette.AMBER_GLOW)
	scrip_badge.add_theme_font_size_override("font_size", 13)
	top_row.add_child(scrip_badge)

	_eng_toggle_btn = Button.new()
	_eng_toggle_btn.text = "[~]"
	_eng_toggle_btn.tooltip_text = "Toggle Expanded Engineering & Operations Readout [~]"
	_eng_toggle_btn.focus_mode = Control.FOCUS_NONE
	_eng_toggle_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_eng_toggle_btn.add_theme_font_size_override("font_size", 10)
	_eng_toggle_btn.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	_eng_toggle_btn.add_theme_color_override("font_hover_color", Palette.BRASS_BRIGHT)
	_eng_toggle_btn.add_theme_stylebox_override("normal", UiCraft.make_plate_style(Color("#222830", 0.92), Palette.BRASS_DIM, 5, 1, false, false))
	_eng_toggle_btn.add_theme_stylebox_override("hover", UiCraft.make_plate_style(Color("#35291c", 0.98), Palette.BRASS_BRIGHT, 5, 1, false, false))
	_eng_toggle_btn.pressed.connect(func() -> void: toggle_engineering_details())
	_eng_toggle_btn.visible = false
	top_row.add_child(_eng_toggle_btn)
	hud_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	stack.mouse_filter = Control.MOUSE_FILTER_PASS
	top_row.mouse_filter = Control.MOUSE_FILTER_PASS

	region_badge = Label.new()
	region_badge.text = "SUNBREAK SHOALS  ·  SAFE HAVEN"
	region_badge.add_theme_color_override("font_color", Palette.VERDIGRIS)
	region_badge.add_theme_font_size_override("font_size", 11)
	stack.add_child(region_badge)

	harbour_badge = Label.new()
	harbour_badge.text = "FIRST LIGHT · TIER 0 DERELICT COVE"
	harbour_badge.add_theme_color_override("font_color", Palette.SAND_GOLD)
	harbour_badge.add_theme_font_size_override("font_size", 11)
	stack.add_child(harbour_badge)

	cue = Label.new()
	cue.custom_minimum_size.x = 388
	cue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cue.add_theme_color_override("font_color", Palette.PARCHMENT)
	cue.add_theme_font_size_override("font_size", 14)
	stack.add_child(cue)

	var meta_row := HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 8)
	meta_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(meta_row)

	notice = Label.new()
	notice.custom_minimum_size.x = 270
	notice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	notice.add_theme_font_size_override("font_size", 12)
	meta_row.add_child(notice)

	weather_badge = Label.new()
	weather_badge.add_theme_color_override("font_color", Palette.BRASS)
	weather_badge.add_theme_font_size_override("font_size", 11)
	weather_badge.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	meta_row.add_child(weather_badge)

	logistics_badge = Label.new()
	logistics_badge.add_theme_color_override("font_color", Color("#7be0b4"))
	logistics_badge.add_theme_font_size_override("font_size", 11)
	logistics_badge.visible = false
	stack.add_child(logistics_badge)

	raid_badge = Label.new()
	raid_badge.add_theme_color_override("font_color", Color("#ff8b78"))
	raid_badge.add_theme_font_size_override("font_size", 11)
	raid_badge.visible = false
	stack.add_child(raid_badge)

	save_alert_badge = Label.new()
	save_alert_badge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	save_alert_badge.add_theme_color_override("font_color", Color("#ff6f61"))
	save_alert_badge.add_theme_font_size_override("font_size", 11)
	save_alert_badge.visible = false
	stack.add_child(save_alert_badge)

func _build_compass() -> void:
	compass_panel = PanelContainer.new()
	compass_panel.anchor_left = 0.5
	compass_panel.anchor_right = 0.5
	compass_panel.offset_left = -168
	compass_panel.offset_right = 168
	compass_panel.offset_top = 14
	compass_panel.offset_bottom = 76
	compass_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass_panel.add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 14, 9, true))
	add_child(compass_panel)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 2)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass_panel.add_child(stack)

	compass_tape = _CompassTape.new()
	compass_tape.custom_minimum_size = Vector2(302, 24)
	compass_tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(compass_tape)

	compass_target = Label.new()
	compass_target.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	compass_target.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	compass_target.add_theme_font_size_override("font_size", 12)
	stack.add_child(compass_target)

func _build_company_ribbon() -> void:
	company_ribbon = PanelContainer.new()
	company_ribbon.name = "CompanyCommandRibbon"
	company_ribbon.anchor_left = 1.0
	company_ribbon.anchor_right = 1.0
	company_ribbon.anchor_top = 0.0
	company_ribbon.anchor_bottom = 0.0
	company_ribbon.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	company_ribbon.offset_left = -454
	company_ribbon.offset_right = -20
	company_ribbon.offset_top = 8
	company_ribbon.offset_bottom = 42
	company_ribbon.mouse_filter = Control.MOUSE_FILTER_STOP
	company_ribbon.add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 4, 1, false))
	add_child(company_ribbon)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	company_ribbon.add_child(row)

	var items := [
		{"id": "menu", "label": "Menu", "tip": "Pause, Logbooks & Snapshots [Esc]"},
		{"id": "chart", "label": "Map", "tip": "Archipelago & Frontier Chart [M]"},
		{"id": "cargo", "label": "Cargo", "tip": "3-Column Cargo & Custody Ledger [L]"},
		{"id": "build", "label": "Build", "tip": "Construction & Mechanical Kit [B]"},
		{"id": "harbour", "label": "Port", "tip": "Visitor Trade, Provisions & Crew [T]"},
		{"id": "civic", "label": "Civic", "tip": "Company Timetable & Civic Ledger [J]"},
		{"id": "fleet", "label": "Fleet", "tip": "Fleet Hangar & AI Supply Pilots [G]"},
		{"id": "sky", "label": "Sky", "tip": "Sky Harbour Mast & Sovereign Dawn [K]"},
	]
	var pill_off := UiCraft.make_plate_style(Color("#1d232b", 0.95), Palette.BRASS_DIM, 3, 1, false, false)
	var pill_hov := UiCraft.make_plate_style(Color("#32271b", 0.99), Palette.BRASS_BRIGHT, 3, 1, false, false)
	for spec in items:
		var cid := str(spec["id"])
		var b := Button.new()
		b.text = str(spec["label"])
		b.tooltip_text = str(spec["tip"])
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 10)
		b.add_theme_color_override("font_color", Palette.PARCHMENT)
		b.add_theme_color_override("font_hover_color", Palette.BRASS_BRIGHT)
		b.add_theme_stylebox_override("normal", pill_off)
		b.add_theme_stylebox_override("hover", pill_hov)
		b.add_theme_stylebox_override("pressed", pill_hov)
		b.pressed.connect(func() -> void: ribbon_action_requested.emit(cid))
		row.add_child(b)
		_ribbon_buttons[cid] = b

func update_company_ribbon(state: Dictionary) -> void:
	if company_ribbon == null:
		return
	var sig := "%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [
		str(state.get("active", "")),
		str(state.get("can_build", true)),
		str(state.get("can_harbour", true)),
		str(state.get("has_hangar", false)),
		str(state.get("hangar_bp_ready", false)),
		str(state.get("can_fleet", false)),
		str(state.get("has_mast", false)),
		str(state.get("mast_bp_ready", false)),
		str(state.get("can_sky", false)),
		str(state.get("k_chart", "M")),
		str(state.get("k_cargo", "L")),
		str(state.get("k_civic", "J")),
		str(state.get("tip_build", "")),
		str(state.get("tip_harbour", "")),
		str(state.get("tip_fleet", "")),
		str(state.get("tip_sky", "")),
	]
	if sig == _last_ribbon_sig:
		return
	_last_ribbon_sig = sig
	var active_id := str(state.get("active", ""))
	var has_h := bool(state.get("has_hangar", false))
	var bp_h := bool(state.get("hangar_bp_ready", false))
	var has_m := bool(state.get("has_mast", false))
	var bp_m := bool(state.get("mast_bp_ready", false))
	var defs := {
		"menu": {"lbl": "Menu", "ok": true, "tip": "Pause, Logbooks & Snapshots [Esc]"},
		"chart": {"lbl": "Map", "ok": true, "tip": "Archipelago & Frontier Chart [%s]" % str(state.get("k_chart", "M"))},
		"cargo": {"lbl": "Cargo", "ok": true, "tip": "3-Column Cargo & Custody Ledger [%s]" % str(state.get("k_cargo", "L"))},
		"build": {"lbl": "Build", "ok": bool(state.get("can_build", true)), "tip": str(state.get("tip_build", "Construction Kit [B]"))},
		"harbour": {"lbl": "Port", "ok": bool(state.get("can_harbour", true)), "tip": str(state.get("tip_harbour", "Visitor & Crew Board [T]"))},
		"civic": {"lbl": "Civic", "ok": true, "tip": "Company Timetable & Civic Ledger [%s]" % str(state.get("k_civic", "J"))},
		"fleet": {"lbl": ("Fleet" if has_h else ("🔨Fleet" if bp_h else "🔒Fleet")), "ok": bool(state.get("can_fleet", false)) or (not has_h and bp_h), "tip": str(state.get("tip_fleet", "Fleet Hangar [G]"))},
		"sky": {"lbl": ("Sky" if has_m else ("🔨Sky" if bp_m else "🔒Sky")), "ok": bool(state.get("can_sky", false)) or (not has_m and bp_m), "tip": str(state.get("tip_sky", "Sky Harbour Mast [K]"))},
	}
	for cid in _ribbon_buttons:
		var b: Button = _ribbon_buttons[cid]
		var d: Dictionary = defs.get(cid, {"lbl": str(cid).capitalize(), "ok": true, "tip": ""})
		var is_act: bool = (str(cid) == active_id)
		var is_ok: bool = bool(d["ok"])
		if b.text != str(d["lbl"]):
			b.text = str(d["lbl"])
		if b.tooltip_text != str(d["tip"]):
			b.tooltip_text = str(d["tip"])
		b.add_theme_stylebox_override("normal", _ribbon_pill_on if is_act else (_ribbon_pill_ok if is_ok else _ribbon_pill_lock))
		b.add_theme_color_override("font_color", Palette.LANTERN if is_act else (Palette.PARCHMENT if is_ok else Color("#8a8275")))

func toggle_engineering_details() -> bool:
	engineering_details_open = not engineering_details_open
	if _eng_toggle_btn != null:
		_eng_toggle_btn.text = "[~−]" if engineering_details_open else "[~+]"
	return engineering_details_open

func _build_action_tray() -> void:
	action_tray = VBoxContainer.new()
	action_tray.anchor_left = 0.0
	action_tray.anchor_right = 1.0
	action_tray.anchor_top = 1.0
	action_tray.anchor_bottom = 1.0
	action_tray.grow_horizontal = Control.GROW_DIRECTION_BOTH
	action_tray.grow_vertical = Control.GROW_DIRECTION_BEGIN
	action_tray.offset_left = 330
	action_tray.offset_right = -308
	action_tray.offset_top = -182
	action_tray.offset_bottom = -50
	action_tray.clip_contents = true
	action_tray.alignment = BoxContainer.ALIGNMENT_END
	action_tray.add_theme_constant_override("separation", 7)
	action_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(action_tray)

	var landing_center := HBoxContainer.new()
	landing_center.alignment = BoxContainer.ALIGNMENT_CENTER
	landing_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_tray.add_child(landing_center)

	landing_panel = PanelContainer.new()
	landing_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	landing_panel.add_theme_stylebox_override("panel", _panel_style(Color(Palette.IRON_DARK, 0.94), Palette.VERDIGRIS, 1, 2, 12, 5))
	landing_panel.hide()
	landing_center.add_child(landing_panel)

	landing_label = Label.new()
	landing_label.add_theme_color_override("font_color", Color("#b8f2d4"))
	landing_label.add_theme_font_size_override("font_size", 13)
	landing_panel.add_child(landing_label)

	var coach_center := HBoxContainer.new()
	coach_center.alignment = BoxContainer.ALIGNMENT_CENTER
	coach_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_tray.add_child(coach_center)

	coach_panel = PanelContainer.new()
	coach_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coach_panel.add_theme_stylebox_override("panel", _coach_style)
	coach_panel.hide()
	coach_center.add_child(coach_panel)

	coach_label = Label.new()
	coach_label.custom_minimum_size = Vector2(540, 0)
	coach_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coach_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coach_label.add_theme_color_override("font_color", Palette.SAIL)
	coach_label.add_theme_font_size_override("font_size", 12)
	coach_panel.add_child(coach_label)

	pills_row = HBoxContainer.new()
	pills_row.alignment = BoxContainer.ALIGNMENT_CENTER
	pills_row.add_theme_constant_override("separation", 6)
	pills_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_tray.add_child(pills_row)

func _build_instruments() -> void:
	instruments_panel = PanelContainer.new()
	instruments_panel.anchor_left = 1.0
	instruments_panel.anchor_right = 1.0
	instruments_panel.anchor_top = 1.0
	instruments_panel.anchor_bottom = 1.0
	instruments_panel.offset_left = -298
	instruments_panel.offset_right = -20
	instruments_panel.offset_top = -182
	instruments_panel.offset_bottom = -16
	instruments_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	instruments_panel.add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 15, 11, true))
	add_child(instruments_panel)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 5)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	instruments_panel.add_child(stack)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(top)

	phase_badge = Label.new()
	phase_badge.text = "AFLOAT"
	phase_badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	phase_badge.add_theme_color_override("font_color", SEA_GLASS)
	phase_badge.add_theme_font_size_override("font_size", 12)
	top.add_child(phase_badge)

	hull_badge = Label.new()
	hull_badge.text = "HULL 100%"
	hull_badge.add_theme_color_override("font_color", Color("#9ec4b7"))
	hull_badge.add_theme_font_size_override("font_size", 11)
	top.add_child(hull_badge)

	vs_value = Label.new()
	vs_value.text = "— 0 m/s"
	vs_value.add_theme_color_override("font_color", Color("#9ec4b7"))
	vs_value.add_theme_font_size_override("font_size", 12)
	top.add_child(vs_value)

	# Analog Glass-Domed Brass Airspeed & Altimeter Mini-Dials flanking crisp numerals!
	var dials := HBoxContainer.new()
	_flight_dials_row = dials
	dials.add_theme_constant_override("separation", 8)
	dials.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(dials)

	speed_dial = _AnalogDial.new("SPD", Palette.BRASS_BRIGHT)
	speed_dial.custom_minimum_size = Vector2(44, 44)
	speed_dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dials.add_child(speed_dial)

	speed_value = Label.new()
	speed_value.text = "0 km/h"
	speed_value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speed_value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	speed_value.add_theme_color_override("font_color", Palette.SAIL)
	speed_value.add_theme_font_size_override("font_size", 19)
	dials.add_child(speed_value)

	alt_dial = _AnalogDial.new("ALT", Palette.VERDIGRIS)
	alt_dial.custom_minimum_size = Vector2(44, 44)
	alt_dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dials.add_child(alt_dial)

	alt_value = Label.new()
	alt_value.text = "0 m"
	alt_value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	alt_value.add_theme_color_override("font_color", Palette.SAIL)
	alt_value.add_theme_font_size_override("font_size", 19)
	dials.add_child(alt_value)

	step_gauge = _StepGauge.new()
	step_gauge.custom_minimum_size = Vector2(230, 14)
	step_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(step_gauge)

	var bars := HBoxContainer.new()
	_flight_bars_row = bars
	bars.add_theme_constant_override("separation", 10)
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(bars)

	throttle_bar = _MetricBar.new("THR", Color("#a9ccb7"))
	throttle_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars.add_child(throttle_bar)

	steam_bar = _MetricBar.new("CABLE", Palette.BRASS_BRIGHT)
	steam_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars.add_child(steam_bar)

	# MP-3 Ashore Satchel & Vessel Hold Readout (replaces aircraft dials inside instruments_panel while walking on foot!)
	_satchel_box = VBoxContainer.new()
	_satchel_box.name = "AshoreSatchelBox"
	_satchel_box.visible = false
	_satchel_box.add_theme_constant_override("separation", 4)
	_satchel_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(_satchel_box)

	_satchel_row1 = Label.new()
	_satchel_row1.add_theme_color_override("font_color", Palette.SAIL)
	_satchel_row1.add_theme_font_size_override("font_size", 12)
	_satchel_box.add_child(_satchel_row1)

	_satchel_row2 = Label.new()
	_satchel_row2.add_theme_color_override("font_color", Color("#b8e6d2"))
	_satchel_row2.add_theme_font_size_override("font_size", 12)
	_satchel_box.add_child(_satchel_row2)

	_satchel_hold = Label.new()
	_satchel_hold.add_theme_color_override("font_color", Palette.SAND_GOLD)
	_satchel_hold.add_theme_font_size_override("font_size", 11)
	_satchel_hold.clip_text = true
	_satchel_hold.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_satchel_box.add_child(_satchel_hold)

	outfit_badge = Label.new()
	outfit_badge.visible = false
	outfit_badge.add_theme_color_override("font_color", Palette.LANTERN)
	outfit_badge.add_theme_font_size_override("font_size", 11)
	stack.add_child(outfit_badge)

	weapons_badge = Label.new()
	weapons_badge.visible = false
	weapons_badge.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	weapons_badge.add_theme_font_size_override("font_size", 11)
	stack.add_child(weapons_badge)

	hud = Label.new()
	hud.visible = false
	stack.add_child(hud)

func _build_controls_footer() -> void:
	controls_panel = PanelContainer.new()
	controls_panel.anchor_left = 0.0
	controls_panel.anchor_top = 1.0
	controls_panel.anchor_bottom = 1.0
	controls_panel.offset_left = 20
	controls_panel.offset_right = 964
	controls_panel.offset_top = -44
	controls_panel.offset_bottom = -14
	controls_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	controls_panel.add_theme_stylebox_override("panel", UiCraft.make_panel_style("footer", 12, 4, false))
	add_child(controls_panel)

	var frow := HBoxContainer.new()
	frow.add_theme_constant_override("separation", 10)
	frow.mouse_filter = Control.MOUSE_FILTER_PASS
	controls_panel.add_child(frow)

	control_hint = Label.new()
	control_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	control_hint.clip_text = true
	control_hint.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	control_hint.add_theme_font_size_override("font_size", 11)
	frow.add_child(control_hint)

	controls_btn = Button.new()
	controls_btn.text = "F1 · Controls & Axes"
	controls_btn.focus_mode = Control.FOCUS_NONE
	controls_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	controls_btn.add_theme_font_size_override("font_size", 11)
	controls_btn.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	controls_btn.add_theme_color_override("font_hover_color", Color("#fff2cc"))
	controls_btn.add_theme_stylebox_override("normal", UiCraft.make_plate_style(Color("#242b34", 0.96), Palette.BRASS, 9, 2, false, false))
	controls_btn.add_theme_stylebox_override("hover", UiCraft.make_plate_style(Color("#362a1d", 0.99), Palette.BRASS_BRIGHT, 9, 2, false, false))
	controls_btn.add_theme_stylebox_override("pressed", UiCraft.make_plate_style(Color("#241b12", 1.0), Palette.AMBER_GLOW, 9, 2, false, true))
	controls_btn.pressed.connect(func() -> void: action_requested.emit(KEY_F1))
	frow.add_child(controls_btn)

func _sync_visibility() -> void:
	var shown := hud_panel.visible
	compass_panel.visible = shown
	if company_ribbon != null:
		company_ribbon.visible = shown
	instruments_panel.visible = shown
	controls_panel.visible = shown
	if belt_panel != null:
		belt_panel.visible = shown and _belt_visible and not _build_visible and not _board_open
	if build_panel != null:
		build_panel.visible = shown and _build_visible and not _board_open
	action_tray.visible = shown and not _board_open
	if not shown and radio_card != null:
		radio_card.visible = false
	if not shown and reticle != null:
		reticle.visible = false

func _build_belt() -> void:
	belt_panel = PanelContainer.new()
	belt_panel.anchor_top = 1.0
	belt_panel.anchor_bottom = 1.0
	belt_panel.offset_left = 20
	belt_panel.offset_right = 312
	belt_panel.offset_top = -86
	belt_panel.offset_bottom = -50
	belt_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	belt_panel.add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 8, 5, false))
	add_child(belt_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	belt_panel.add_child(row)

	var labels := ["1 Hammer", "2 Hook", "3 Lantern"]
	for i in 3:
		var b := Button.new()
		b.text = labels[i]
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 11)
		b.add_theme_color_override("font_color", Palette.PARCHMENT)
		b.add_theme_color_override("font_hover_color", Palette.BRASS_BRIGHT)
		b.add_theme_stylebox_override("normal", _secondary_normal)
		b.add_theme_stylebox_override("hover", _secondary_hover)
		b.add_theme_stylebox_override("pressed", _primary_hover)
		var slot_key := KEY_1 + i
		b.pressed.connect(func() -> void: action_requested.emit(slot_key))
		row.add_child(b)
		_belt_buttons.append(b)
	belt_panel.visible = false

func update_belt(shown: bool, active_slot: int, key_labels := ["1", "2", "3"]) -> void:
	_belt_visible = shown
	if belt_panel == null:
		return
	belt_panel.visible = hud_panel.visible and _belt_visible and not _build_visible
	if not belt_panel.visible:
		return
	var names := ["Hammer", "Hook", "Lantern"]
	for i in _belt_buttons.size():
		var b := _belt_buttons[i]
		var on := (i == active_slot)
		var kl := str(key_labels[i]) if i < key_labels.size() else str(i + 1)
		b.text = "[%s] %s" % [kl, names[i]]
		b.add_theme_stylebox_override("normal", _primary_normal if on else _secondary_normal)
		b.add_theme_color_override("font_color", Palette.LANTERN if on else Palette.PARCHMENT_DIM)

func _build_kit_panel() -> void:
	build_panel = PanelContainer.new()
	build_panel.anchor_top = 1.0
	build_panel.anchor_bottom = 1.0
	build_panel.offset_left = 20
	build_panel.offset_right = 964
	build_panel.offset_top = -224
	build_panel.offset_bottom = -94
	build_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	build_panel.add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 10, 6, true))
	add_child(build_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	build_panel.add_child(col)

	var cat_row := HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 4)
	col.add_child(cat_row)
	var cat_off := UiCraft.make_plate_style(Color("#1b2027", 0.94), Palette.BRASS_DIM, 6, 2, false, false)
	var cat_hov := UiCraft.make_plate_style(Color("#32261a", 0.98), Palette.BRASS_BRIGHT, 6, 2, false, false)
	for cspec in BUILD_CATEGORIES:
		var cid := str(cspec["id"])
		var cb := Button.new()
		cb.text = str(cspec["label"])
		cb.focus_mode = Control.FOCUS_NONE
		cb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cb.add_theme_font_size_override("font_size", 10)
		cb.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
		cb.add_theme_color_override("font_hover_color", Palette.BRASS_BRIGHT)
		cb.add_theme_stylebox_override("normal", cat_off)
		cb.add_theme_stylebox_override("hover", cat_hov)
		cb.pressed.connect(func() -> void:
			set_build_category(cid)
			build_category_selected.emit(cid)
		)
		cat_row.add_child(cb)
		_build_cat_buttons[cid] = cb

	_build_prev_btn = Button.new()
	_build_prev_btn.text = "◀ Prev"
	_build_prev_btn.tooltip_text = "Previous Kit Page [Shift+Tab]"
	_build_prev_btn.focus_mode = Control.FOCUS_NONE
	_build_prev_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_build_prev_btn.add_theme_font_size_override("font_size", 10)
	_build_prev_btn.add_theme_color_override("font_color", Palette.PARCHMENT)
	_build_prev_btn.add_theme_stylebox_override("normal", cat_off)
	_build_prev_btn.add_theme_stylebox_override("hover", cat_hov)
	_build_prev_btn.pressed.connect(func() -> void: build_page_stepped.emit(-1))
	cat_row.add_child(_build_prev_btn)

	_build_next_btn = Button.new()
	_build_next_btn.text = "[Tab] ▶"
	_build_next_btn.tooltip_text = "Next Kit Page [Tab]"
	_build_next_btn.focus_mode = Control.FOCUS_NONE
	_build_next_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_build_next_btn.add_theme_font_size_override("font_size", 10)
	_build_next_btn.add_theme_color_override("font_color", Palette.PARCHMENT)
	_build_next_btn.add_theme_stylebox_override("normal", cat_off)
	_build_next_btn.add_theme_stylebox_override("hover", cat_hov)
	_build_next_btn.pressed.connect(func() -> void: build_page_stepped.emit(1))
	cat_row.add_child(_build_next_btn)

	_build_milestone_btn = Button.new()
	_build_milestone_btn.text = "★ Twin Hangar"
	_build_milestone_btn.tooltip_text = "Jump straight to the next Harbour Milestone structure"
	_build_milestone_btn.focus_mode = Control.FOCUS_NONE
	_build_milestone_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_build_milestone_btn.add_theme_font_size_override("font_size", 10)
	_build_milestone_btn.add_theme_color_override("font_color", Palette.LANTERN)
	_build_milestone_btn.add_theme_color_override("font_hover_color", Palette.BRASS_BRIGHT)
	_build_milestone_btn.add_theme_stylebox_override("normal", _cat_pill_on)
	_build_milestone_btn.add_theme_stylebox_override("hover", cat_hov)
	_build_milestone_btn.visible = false
	_build_milestone_btn.pressed.connect(func() -> void:
		if not _milestone_kit_id.is_empty():
			build_milestone_selected.emit(_milestone_kit_id)
	)
	cat_row.add_child(_build_milestone_btn)

	_build_boss_btn = Button.new()
	_build_boss_btn.text = "[F8] Boss"
	_build_boss_btn.tooltip_text = "Toggle Boss Mode [F8]: Free Build & All Blueprints (plus Boss Supply Crate in [Esc] Pause Menu)"
	_build_boss_btn.focus_mode = Control.FOCUS_NONE
	_build_boss_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_build_boss_btn.add_theme_font_size_override("font_size", 10)
	_build_boss_btn.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	_build_boss_btn.add_theme_color_override("font_hover_color", Palette.BRASS_BRIGHT)
	_build_boss_btn.add_theme_stylebox_override("normal", cat_off)
	_build_boss_btn.add_theme_stylebox_override("hover", cat_hov)
	_build_boss_btn.pressed.connect(func() -> void: boss_mode_toggled.emit())
	cat_row.add_child(_build_boss_btn)

	_build_stock_lbl = Label.new()
	_build_stock_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_stock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_build_stock_lbl.clip_text = true
	_build_stock_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_build_stock_lbl.add_theme_color_override("font_color", Color("#b8e6d2"))
	_build_stock_lbl.add_theme_font_size_override("font_size", 10)
	cat_row.add_child(_build_stock_lbl)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	col.add_child(top)
	_build_status_lbl = Label.new()
	_build_status_lbl.text = "BUILD KIT MODE  ·  [Q/E] Rotate  [F] Place  [X] Deconstruct (100% Refund)"
	_build_status_lbl.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	_build_status_lbl.add_theme_font_size_override("font_size", 11)
	_build_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_status_lbl.clip_text = true
	_build_status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(_build_status_lbl)

	_build_inspect_lbl = Label.new()
	_build_inspect_lbl.text = ""
	_build_inspect_lbl.add_theme_color_override("font_color", Palette.SAND_GOLD)
	_build_inspect_lbl.add_theme_font_size_override("font_size", 10)
	_build_inspect_lbl.clip_text = true
	_build_inspect_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(_build_inspect_lbl)

	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 3)
	col.add_child(grid)

	var names := ["1 Piling", "2 Wharf", "3 Walk", "4 Bridge", "5 Stairs", "6 Pylon", "7 Crane", "8 Bench", "9 Fuel", "0 Shack"]
	for i in 10:
		var b := Button.new()
		b.text = names[i]
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.add_theme_font_size_override("font_size", 10)
		b.add_theme_color_override("font_color", Palette.PARCHMENT)
		b.add_theme_stylebox_override("normal", _secondary_normal)
		b.add_theme_stylebox_override("hover", _secondary_hover)
		var slot_i := i
		var kc := KEY_1 + i if i < 9 else KEY_0
		b.pressed.connect(func() -> void:
			if build_category == "all":
				action_requested.emit(kc)
			elif slot_i < _build_slot_indices.size():
				build_piece_selected.emit(_build_slot_indices[slot_i])
		)
		grid.add_child(b)
		_build_buttons.append(b)
	build_panel.visible = false

static func piece_matches_category(kp: Resource, cat_id: String) -> bool:
	if cat_id == "all" or kp == null:
		return true
	var kid := str(kp.id)
	match cat_id:
		"docks":
			return kid in ["piling_post", "wharf_deck", "walkway_ramp", "rope_bridge", "stairs_flight", "covered_pier", "stone_foundation", "truss_beam", "cliff_bracket", "hangar_slip"]
		"harbour":
			return kid in ["workbench_shed", "fuel_pump_dock", "watch_lantern_shack", "tavern_hall", "crew_bunkhouse", "flak_turret_dock", "hangar_slip", "market_hall", "warehouse_depot", "outpost_beacon", "airship_mast"]
		"rigging":
			return kid in ["pylon_post", "crane_davit", "brass_slip_winch", "cliff_cargo_lift", "cable_anchor_block", "steel_truss_pylon", "rope_drum_winch", "rail_track_segment", "funicular_station", "heavy_gantry_crane", "skycar_anchor_tower", "skycar_drive_station", "skycar_boarding_platform"]
		"power":
			return kid in ["drive_axle", "pillow_bearing", "brass_gear_wheel", "overhead_pulley", "drive_belt_span", "stone_counterweight", "hand_crank_stand", "waterwheel_mill", "sail_windmill", "steam_boiler_engine", "diesel_generator_engine", "flywheel_governor"]
		"industry":
			return kid in ["modular_transfer_station", "sawmill_station", "foundry_furnace", "ropeworks_loft", "machine_workshop", "biofuel_still"]
	return true

func filtered_build_indices(catalog_items: Array, cat_id := "") -> Array[int]:
	var cid := build_category if cat_id.is_empty() else cat_id
	var out: Array[int] = []
	for i in catalog_items.size():
		if piece_matches_category(catalog_items[i], cid):
			out.append(i)
	return out

func set_build_category(cat_id: String) -> void:
	build_category = cat_id if not cat_id.is_empty() else "all"
	build_cat_page = 0

func slot_global_index(slot_i: int) -> int:
	if slot_i >= 0 and slot_i < _build_slot_indices.size():
		return _build_slot_indices[slot_i]
	return -1

func update_build_hud(shown: bool, active_idx: int, catalog_items: Array, res: Dictionary, town_author: bool, snapped: bool, valid: bool, reason: String, yaw_deg := 0, unlocked_blueprints: Array = [], pool_label := "First Light Warehouse", milestone_spec: Dictionary = {}, boss_mode := false) -> void:
	_build_visible = shown
	if action_tray != null:
		action_tray.offset_left = 20 if _build_visible else 330
	if build_panel == null:
		return
	build_panel.visible = hud_panel.visible and _build_visible and not _board_open
	if belt_panel != null:
		belt_panel.visible = hud_panel.visible and _belt_visible and not _build_visible and not _board_open
	if not build_panel.visible:
		return
	var free_b := town_author or boss_mode
	if _build_boss_btn != null:
		_build_boss_btn.visible = not town_author
		var b_lbl := "★ BOSS [F8]" if boss_mode else "[F8] Boss"
		if _build_boss_btn.text != b_lbl:
			_build_boss_btn.text = b_lbl
		_build_boss_btn.add_theme_stylebox_override("normal", _primary_normal if boss_mode else _cat_pill_off)
		_build_boss_btn.add_theme_color_override("font_color", Palette.LANTERN if boss_mode else Palette.PARCHMENT_DIM)
	_milestone_kit_id = str(milestone_spec.get("kit_id", "")) if not town_author else ""
	if _build_milestone_btn != null:
		_build_milestone_btn.visible = not _milestone_kit_id.is_empty()
		if _build_milestone_btn.visible:
			var mkp: Resource = KitCatalog.get_piece(_milestone_kit_id)
			var m_locked := (not free_b) and mkp != null and bool(mkp.requires_blueprint) and not (_milestone_kit_id in unlocked_blueprints)
			var m_short := str(milestone_spec.get("short", "Milestone"))
			var m_txt := "★ %s%s" % [("🔒 " if m_locked else ""), m_short]
			if _build_milestone_btn.text != m_txt:
				_build_milestone_btn.text = m_txt
			var m_tip := ("%s — 🔒 Buy blueprint at %s (click to pin Compass & inspect)" % [str(mkp.display_name), KitCatalog.blueprint_source_label(_milestone_kit_id)]) if m_locked else (("%s (%s) — click to select immediately" % [str(mkp.display_name), "BOSS FREE" if boss_mode else str(mkp.cost_text())]) if mkp != null else m_short)
			if _build_milestone_btn.tooltip_text != m_tip:
				_build_milestone_btn.tooltip_text = m_tip
			var m_idx := KitCatalog.index_of(_milestone_kit_id)
			_build_milestone_btn.add_theme_stylebox_override("normal", _primary_normal if m_idx == active_idx else (_build_locked_style if m_locked else _cat_pill_on))
			_build_milestone_btn.add_theme_color_override("font_color", Color("#ffae82") if m_locked else Palette.LANTERN)
	var filt := filtered_build_indices(catalog_items)
	if filt.is_empty():
		filt = filtered_build_indices(catalog_items, "all")
	var total_pages := maxi(1, ceili(float(filt.size()) / 10.0))
	var page := (active_idx / 10) if build_category == "all" else clampi(build_cat_page, 0, total_pages - 1)
	if build_category != "all":
		var fpos := filt.find(active_idx)
		if fpos >= 0:
			page = fpos / 10
			build_cat_page = page
	for cid_k in _build_cat_buttons:
		var cb: Button = _build_cat_buttons[cid_k]
		var is_c: bool = (str(cid_k) == build_category)
		cb.add_theme_stylebox_override("normal", _cat_pill_on if is_c else _cat_pill_off)
		cb.add_theme_color_override("font_color", Palette.LANTERN if is_c else Palette.PARCHMENT_DIM)
	var prefix := "TOWN STUDIO [F9] FREE" if town_author else ("BUILD KIT ★ BOSS MODE" if boss_mode else "BUILD KIT")
	var snap_txt := "SNAP LOCKED" if snapped else "FREE PLACE (Alt: Free)"
	var active_kp: Resource = catalog_items[active_idx] if (active_idx >= 0 and active_idx < catalog_items.size()) else null
	var piece_name := str(active_kp.display_name) if active_kp != null else ""
	var rot_tag := "%d°" % (posmod(yaw_deg, 360))
	var st_txt := reason if (not valid and not reason.is_empty()) else ("%s · %s" % [snap_txt, reason] if not reason.is_empty() else snap_txt)
	_build_status_lbl.text = "%s (%d/%d) · %s [%s] · %s" % [prefix, page + 1, total_pages, piece_name, rot_tag, st_txt]
	_build_status_lbl.add_theme_color_override("font_color", Color("#ff8f70") if not valid else (Color("#5ef5c8") if snapped else (Palette.AMBER_GLOW if free_b else Palette.BRASS_BRIGHT)))
	if _build_inspect_lbl != null and active_kp != null:
		var sum_s := str(active_kp.summary)
		var is_remote_pool := (pool_label != "First Light Warehouse")
		var is_act_locked := (not free_b) and bool(active_kp.requires_blueprint) and not (str(active_kp.id) in unlocked_blueprints)
		var can_aff := _can_afford_piece(active_kp, res)
		if is_act_locked:
			_set_lbl(_build_inspect_lbl, "%s  ·  🔒 Blueprint: %s  ·  Pool: %s" % [sum_s, KitCatalog.blueprint_source_label(str(active_kp.id)), pool_label])
			_set_lbl_col(_build_inspect_lbl, Color("#ffae82"))
		elif town_author:
			_set_lbl(_build_inspect_lbl, "%s  ·  ✓ Free  ·  Pool: %s" % [sum_s, pool_label])
			_set_lbl_col(_build_inspect_lbl, Color("#8ef0cb"))
		elif boss_mode:
			var b_guide := KitCatalog.missing_materials_guide(active_kp, res, is_remote_pool)
			var norm_note := ("Normal how-to: %s" % str(b_guide["first_how"])) if not bool(b_guide["ready"]) else sum_s
			_set_lbl(_build_inspect_lbl, "★ BOSS FREE (Normal: %s)  ·  %s" % [str(active_kp.cost_text()), norm_note])
			_set_lbl_col(_build_inspect_lbl, Palette.LANTERN)
		elif can_aff:
			_set_lbl(_build_inspect_lbl, "%s  ·  ✓ Ready (%s)  ·  Pool: %s" % [sum_s, str(active_kp.cost_text()), pool_label])
			_set_lbl_col(_build_inspect_lbl, Color("#8ef0cb"))
		else:
			var m_guide := KitCatalog.missing_materials_guide(active_kp, res, is_remote_pool)
			_set_lbl(_build_inspect_lbl, "Missing: %s  ·  HOW TO GET: %s  ·  ([F8] Boss Mode)" % [str(m_guide["missing_short"]), str(m_guide["all_how"])])
			_set_lbl_col(_build_inspect_lbl, Palette.SAND_GOLD)
	var ind_sum := int(res.get("ingot_metal", 0)) + int(res.get("gears", 0)) + int(res.get("shafts", 0)) + int(res.get("reinforced_cable", 0)) + int(res.get("coal_coke", 0))
	if page >= 3 or build_category in ["power", "industry", "rigging"] or ind_sum > 0:
		_build_stock_lbl.text = "Dw:%d Sc:%d Pl:%d Rp:%d Br:%d Ft:%d | In:%d Gr:%d Sh:%d Rc:%d Ck:%d" % [
			int(res.get("driftwood", 0)), int(res.get("scrap", 0)), int(res.get("planks", 0)),
			int(res.get("rope", 0)), int(res.get("brass", 0)), int(res.get("fittings", 0)),
			int(res.get("ingot_metal", 0)), int(res.get("gears", 0)), int(res.get("shafts", 0)),
			int(res.get("reinforced_cable", 0)), int(res.get("coal_coke", 0)),
		]
	else:
		_build_stock_lbl.text = "Dw:%d Sc:%d Pl:%d Rp:%d Br:%d Ft:%d" % [
			int(res.get("driftwood", 0)), int(res.get("scrap", 0)), int(res.get("planks", 0)),
			int(res.get("rope", 0)), int(res.get("brass", 0)), int(res.get("fittings", 0)),
		]
	var short_names := {
		"piling_post": "Piling", "wharf_deck": "Wharf", "walkway_ramp": "Walkway",
		"rope_bridge": "Bridge", "stairs_flight": "Stairs", "pylon_post": "Pylon",
		"crane_davit": "Crane", "workbench_shed": "Bench", "fuel_pump_dock": "Fuel Dock",
		"watch_lantern_shack": "Watch Hut", "brass_slip_winch": "Slip Winch", "covered_pier": "Cover Pier",
		"cliff_cargo_lift": "Cliff Hoist", "tavern_hall": "Tavern", "crew_bunkhouse": "Bunkhouse",
		"flak_turret_dock": "Flak Turret", "hangar_slip": "Twin Hangar", "market_hall": "Market Hall",
		"warehouse_depot": "Warehouse", "outpost_beacon": "Outpost Mast", "airship_mast": "Sky Mast",
		"stone_foundation": "Stone Base", "truss_beam": "Truss Span", "cliff_bracket": "Cliff Brkt",
		"cable_anchor_block": "Cable Blk", "steel_truss_pylon": "Truss Pylon", "drive_axle": "Drive Axle",
		"pillow_bearing": "Bearing", "brass_gear_wheel": "Gear Box", "overhead_pulley": "Pulley",
		"rope_drum_winch": "Drum Winch", "drive_belt_span": "Drive Belt", "stone_counterweight": "Counterwt",
		"modular_transfer_station": "Transfer",
		"hand_crank_stand": "Hand Crank", "waterwheel_mill": "Waterwheel", "sail_windmill": "Windmill",
		"steam_boiler_engine": "Steam Boiler", "diesel_generator_engine": "Diesel Gen", "flywheel_governor": "Flywheel",
		"sawmill_station": "Sawmill", "foundry_furnace": "Foundry", "ropeworks_loft": "Ropeworks",
		"machine_workshop": "Workshop", "biofuel_still": "Biofuel",
		"rail_track_segment": "Rail Bed", "funicular_station": "Funicular", "heavy_gantry_crane": "Gantry Crane",
		"skycar_anchor_tower": "Sky Tower", "skycar_drive_station": "Sky Drive", "skycar_boarding_platform": "Sky Platform",
	}
	_build_slot_indices.clear()
	var base_i := page * 10
	for i in _build_buttons.size():
		var b := _build_buttons[i]
		var f_idx := base_i + i
		if f_idx >= filt.size():
			b.visible = false
			continue
		b.visible = true
		var idx := filt[f_idx]
		_build_slot_indices.append(idx)
		var kp: Resource = catalog_items[idx]
		var key_n := str((i + 1) % 10)
		var sname := str(short_names.get(str(kp.id), str(kp.display_name).get_slice(" ", 0)))
		var is_locked := (not free_b) and bool(kp.requires_blueprint) and not (str(kp.id) in unlocked_blueprints)
		var afford := free_b or _can_afford_piece(kp, res)
		var ctxt: String = "Free" if free_b else str(kp.cost_text())
		if not free_b and kp.cost.size() >= 3:
			var abbr := {
				"driftwood": "Dw", "scrap": "Sc", "planks": "Pl", "rope": "Rp", "brass": "Br", "fittings": "Ft",
				"hemp_fibre": "Hf", "ingot_metal": "In", "gears": "Gr", "shafts": "Sh", "reinforced_cable": "Rc", "coal_coke": "Ck",
			}
			var cp: Array[String] = []
			for ck in kp.cost:
				cp.append("%d%s" % [int(kp.cost[ck]), str(abbr.get(str(ck), str(ck).left(2).capitalize()))])
			ctxt = " ".join(cp)
		var lock_p := "🔒 " if is_locked else ""
		b.text = "[%s] %s%s (%s)" % [key_n, lock_p, sname, ctxt]
		var how_tip := ""
		if not free_b and not is_locked and not afford:
			var bg_tip := KitCatalog.missing_materials_guide(kp, res, pool_label != "First Light Warehouse")
			how_tip = " · Missing %s -> %s" % [str(bg_tip["missing_short"]), str(bg_tip["all_how"])]
		b.tooltip_text = "%s — %s%s%s" % [str(kp.display_name), str(kp.summary), (" · 🔒 " + KitCatalog.blueprint_source_label(str(kp.id))) if is_locked else "", how_tip]
		var on := (idx == active_idx)
		if on:
			b.add_theme_stylebox_override("normal", _primary_normal)
			b.add_theme_color_override("font_color", Palette.LANTERN)
		elif is_locked:
			b.add_theme_stylebox_override("normal", _build_locked_style)
			b.add_theme_color_override("font_color", Color("#918678"))
		elif afford:
			b.add_theme_stylebox_override("normal", _build_afford_style)
			b.add_theme_color_override("font_color", Color("#cff5e3"))
		else:
			b.add_theme_stylebox_override("normal", _secondary_normal)
			b.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)

static func _can_afford_piece(kp: Resource, res: Dictionary) -> bool:
	if kp == null:
		return false
	for ck in kp.cost:
		if int(res.get(ck, 0)) < int(kp.cost[ck]):
			return false
	return true

func show_radio(speaker_id: String, line: String, channel := "RADIO", duration := 8.5) -> void:
	if radio_card != null:
		radio_card.show_beat(speaker_id, line, channel, duration)
		if not hud_panel.visible:
			radio_card.visible = false

func tick_radio(dt: float) -> void:
	if radio_card != null:
		radio_card.tick_card(dt, hud_panel.visible)

func set_board_open(opened: bool) -> void:
	_board_open = opened
	action_tray.visible = hud_panel.visible and not _board_open
	if build_panel != null:
		build_panel.visible = hud_panel.visible and _build_visible and not _board_open
	if belt_panel != null:
		belt_panel.visible = hud_panel.visible and _belt_visible and not _build_visible and not _board_open

func update_header(craft_name: String, scrip_total: int, cargo_kg: float, weather_report: String, flashing: bool, region_name := "", region_danger := "", region_safe := true) -> void:
	_set_lbl(craft_badge, craft_name.to_upper())
	_set_lbl(scrip_badge, "%d scrip" % scrip_total)
	var show_cargo := cargo_kg > 0.5
	if cargo_badge.visible != show_cargo:
		cargo_badge.visible = show_cargo
	if show_cargo:
		_set_lbl(cargo_badge, "%d kg" % roundi(cargo_kg))
	_set_lbl(weather_badge, weather_report)
	if not region_name.is_empty():
		_set_lbl(region_badge, "%s  ·  %s" % [region_name.to_upper(), region_danger])
		_set_lbl_col(region_badge, Palette.VERDIGRIS if region_safe else Palette.CRIMSON.lightened(0.22))
	_set_lbl_col(cue, Palette.BRASS_BRIGHT if flashing else Palette.PARCHMENT)

func update_compass(heading_yaw: float, bearing_rad: float, target_name: String, range_m: float, has_target: bool) -> void:
	compass_tape.set_state(heading_yaw, bearing_rad, has_target and range_m >= 6.0)
	if has_target and not target_name.is_empty():
		_set_lbl(compass_target, "%s  ·  At berth" % target_name if range_m < 6.0 else "%s  ·  %d m" % [target_name, roundi(range_m)])
	else:
		_set_lbl(compass_target, target_name if not target_name.is_empty() else "Open archipelago")

func update_flight_instruments(phase: String, speed_mps: float, altitude_m: float, vs_mps: float, throttle: float, steam: float, firing: bool, on_step: bool, is_airship := false) -> void:
	_set_lbl(phase_badge, phase.to_upper())
	if on_step:
		_set_lbl_col(phase_badge, Palette.LANTERN)
	elif phase == "Airborne" or phase == "Under way":
		_set_lbl_col(phase_badge, Color("#9fd4d9"))
	else:
		_set_lbl_col(phase_badge, SEA_GLASS)
	_set_lbl(speed_value, "%d km/h" % roundi(speed_mps * 3.6))
	_set_lbl(alt_value, "%d m" % roundi(maxf(0.0, altitude_m)))
	if speed_dial != null:
		speed_dial.set_fraction(clampf(absf(speed_mps) / (30.0 if is_airship else 62.0), 0.0, 1.0), Palette.AMBER_GLOW if on_step else Palette.BRASS_BRIGHT)
	if alt_dial != null:
		alt_dial.set_fraction(clampf(maxf(0.0, altitude_m) / 420.0, 0.0, 1.0), Palette.VERDIGRIS if vs_mps >= -0.8 else Palette.CRIMSON.lightened(0.2))
	if absf(vs_mps) < 0.35:
		_set_lbl(vs_value, "— 0.0 m/s")
	elif vs_mps > 0.0:
		_set_lbl(vs_value, "▲ +%.1f m/s" % vs_mps)
	else:
		_set_lbl(vs_value, "▼ %.1f m/s" % vs_mps)
	step_gauge.set_state(speed_mps, on_step, is_airship)
	if is_airship:
		throttle_bar.set_value("PWR", absf(throttle), "%+d%%" % roundi(throttle * 100.0), Palette.LANTERN if throttle < -0.05 else Color("#a9ccb7"))
		steam_bar.set_value("TRIM", clampf((vs_mps + 6.0) / 12.0, 0.0, 1.0), "%+.1f" % vs_mps, Color("#9fd4d9"))
	else:
		throttle_bar.set_value("THR", clampf(throttle, 0.0, 1.0), "%d%%" % roundi(throttle * 100.0), Color("#a9ccb7"))
		var cable_ratio := float(cable_spools) / float(maxi(1, cable_cap))
		if tow_override_active:
			var tcol := Color("#6dffb0") if tow_override_val < 0.55 else (Palette.AMBER_GLOW if tow_override_val < 0.82 else Color("#ff5b42"))
			steam_bar.set_value(tow_override_label, tow_override_val, "%d%%" % roundi(tow_override_val * 100.0), tcol)
		else:
			steam_bar.set_value("CABLE", cable_ratio, "%d/%d spools" % [cable_spools, cable_cap], Palette.BRASS_BRIGHT if cable_spools > 0 else Color("#7d6a4a"))

func set_cable_gauge(spools: int, cap: int) -> void:
	cable_spools = spools
	cable_cap = maxi(1, cap)
	tow_override_active = false

func set_tow_gauge(tension: float, caption_txt: String) -> void:
	tow_override_active = true
	tow_override_val = clampf(tension, 0.0, 1.0)
	tow_override_label = caption_txt

func update_harbour_hud(tier_txt: String, crew_count: int, berths: int, visitor_state: String, visitor_name: String, shift_idx := 0, meals := 0, fish_baskets := 0) -> void:
	if harbour_badge == null:
		return
	var v_bit := ""
	if visitor_state == "docked":
		v_bit = "  ·  ✈ %s DOCKED [T]" % visitor_name
	elif visitor_state == "approaching":
		v_bit = "  ·  ✈ %s INBOUND" % visitor_name
	var meal_bit := "  ·  Shift %d · Meals %d · Fish %d" % [shift_idx, meals, fish_baskets] if (shift_idx > 0 or meals > 0 or fish_baskets > 0) else ""
	_set_lbl(harbour_badge, "%s  ·  Crew %d/%d%s%s" % [tier_txt.to_upper(), crew_count, berths, meal_bit, v_bit])
	_set_lbl_col(harbour_badge, Palette.LANTERN if visitor_state == "docked" else Palette.SAND_GOLD)

func update_save_status(save_blocked: bool, save_err := "") -> void:
	if save_alert_badge == null:
		return
	if save_blocked:
		if not save_alert_badge.visible:
			save_alert_badge.visible = true
		_set_lbl(save_alert_badge, "⚠ LOGBOOK READ ERROR · SAVING PAUSED — Press [Esc] to Archive & Recover")
		_set_lbl_col(save_alert_badge, Color("#ff6b5e"))
	elif not save_err.is_empty():
		if not save_alert_badge.visible:
			save_alert_badge.visible = true
		_set_lbl(save_alert_badge, "⚠ SAVE ERROR: %s — Press [Esc] Logbooks" % save_err)
		_set_lbl_col(save_alert_badge, Palette.AMBER_GLOW)
	elif save_alert_badge.visible:
		save_alert_badge.visible = false

func update_raid_hud(summary: Dictionary) -> void:
	if raid_badge == null:
		return
	var st := str(summary.get("state", "calm"))
	var dmg := int(summary.get("damaged", 0))
	var peace := bool(summary.get("peaceful", false))
	var f_cid := str(summary.get("target_frontier_cid", ""))
	var t_lbl := str(summary.get("target_label", "First Light Bay"))
	var f_blk := int(summary.get("blockaded_frontier", 0))
	if peace:
		if not raid_badge.visible:
			raid_badge.visible = true
		_set_lbl(raid_badge, "☮ PEACEFUL HARBOUR  ·  Raids disabled ([F1] Settings)%s" % (" · %d damaged" % dmg if dmg > 0 else ""))
		_set_lbl_col(raid_badge, Palette.VERDIGRIS)
		return
	if st == "warning":
		if not raid_badge.visible:
			raid_badge.visible = true
		var hdr := ("RAID (%s)" % t_lbl) if not f_cid.is_empty() else "RAID BELL WARNING"
		_set_lbl(raid_badge, "🔔 %s: %ds · [B] Flak / [U] Tribute" % [hdr, ceili(float(summary.get("warning_left", 0.0)))])
		_set_lbl_col(raid_badge, Palette.AMBER_GLOW)
	elif st == "raid":
		if not raid_badge.visible:
			raid_badge.visible = true
		var hdr_r := ("RAID (%s)" % t_lbl) if not f_cid.is_empty() else "UNDER RAID"
		_set_lbl(raid_badge, "⚔ %s: %d · [U] Tribute / Flak / [Ctrl]" % [hdr_r, int(summary.get("raiders", 1))])
		_set_lbl_col(raid_badge, Color("#ff7566"))
	elif f_blk > 0:
		if not raid_badge.visible:
			raid_badge.visible = true
		_set_lbl(raid_badge, "⚠ %d FR BLOCKADED (%d dmg) · Repair [F] (1Dw+1Sc)" % [f_blk, dmg])
		_set_lbl_col(raid_badge, Color("#ff8a65"))
	elif dmg > 0:
		if not raid_badge.visible:
			raid_badge.visible = true
		_set_lbl(raid_badge, "🔧 %d DAMAGED KIT · Hammer [1]+[F] or Workbench [5] (1 Dw + 1 Sc)" % dmg)
		_set_lbl_col(raid_badge, Palette.AMBER_GLOW)
	elif raid_badge.visible:
		raid_badge.visible = false

func update_logistics_hud(summary: Dictionary, spools: int, crew_warns: Array[String] = [], power_summary: Dictionary = {}, industry_summary: Dictionary = {}, freight_summary: Dictionary = {}, skycar_summary: Dictionary = {}, growth_summary: Dictionary = {}) -> void:
	if logistics_badge == null:
		return
	var total := int(summary.get("total", 0))
	var cranes_held := int(summary.get("cranes_held", 0))
	var exposed_rain := int(summary.get("exposed_rain", 0))
	var hand_crank := int(summary.get("hand_crank", 0))
	var warn := str(summary.get("warning", ""))
	var prev: Dictionary = summary.get("preview", {})
	var pw_sources := int(power_summary.get("sources", 0))
	var pw_warn := str(power_summary.get("warning", ""))
	var ind_cnt := int(industry_summary.get("count", 0))
	var ind_warn := str(industry_summary.get("warning", ""))
	var fr_inc := int(freight_summary.get("inclines", 0))
	var fr_hlt := int(freight_summary.get("halted", 0))
	var sc_lines := int(skycar_summary.get("lines", 0))
	var sc_open := int(skycar_summary.get("open", 0))
	var gr_cnt := int(growth_summary.get("grown_districts", 0))
	if total <= 0 and cranes_held <= 0 and exposed_rain <= 0 and hand_crank <= 0 and warn.is_empty() and prev.is_empty() and crew_warns.is_empty() and pw_sources <= 0 and pw_warn.is_empty() and ind_cnt <= 0 and ind_warn.is_empty() and fr_inc <= 0 and sc_lines <= 0 and gr_cnt <= 0:
		if logistics_badge.visible:
			logistics_badge.visible = false
		if _eng_toggle_btn != null and _eng_toggle_btn.visible:
			_eng_toggle_btn.visible = false
		return
	if not logistics_badge.visible:
		logistics_badge.visible = true
	var has_secondary := pw_sources > 0 or ind_cnt > 0 or fr_inc > 0 or sc_lines > 0 or gr_cnt > 0
	if _eng_toggle_btn != null and _eng_toggle_btn.visible != has_secondary:
		_eng_toggle_btn.visible = has_secondary
		_eng_toggle_btn.text = "[~−]" if engineering_details_open else "[~+]"
	var active := int(summary.get("active", 0))
	var idle := int(summary.get("idle", 0))
	var rate := int(summary.get("throughput_per_min", 0))
	var damaged := int(summary.get("damaged", 0))
	if not prev.is_empty():
		var dist_m := float(prev.get("dist", 0.0))
		var max_m := float(prev.get("max_span", 145.0))
		var sag_m := float(prev.get("sag", 0.5))
		var clr_m := float(prev.get("clearance", 1.0))
		var ok_p := bool(prev.get("valid", true))
		var to_lbl := str(prev.get("to_label", ""))
		var route_s := "%s -> %s" % [str(prev.get("from_label", "Anchor")), to_lbl] if not to_lbl.is_empty() else str(prev.get("from_label", "Anchor"))
		var nxt_c := str(prev.get("next_crate", ""))
		var nxt_tag := (" · next: " + nxt_c) if not nxt_c.is_empty() else ""
		_set_lbl(logistics_badge, "CABLE PREVIEW (%s) · %.0f/%.0fm · sag %.1fm · clr %.1fm · buf %d/%d%s" % [
			route_s, dist_m, max_m, sag_m, clr_m,
			int(prev.get("buffer_used", 0)), int(prev.get("buffer_cap", 6)), nxt_tag
		])
		_set_lbl_col(logistics_badge, Color("#5ce8d4") if ok_p else Color("#ff7566"))
		return
	var out_txt := ""
	var out_col := Color("#7be0b4")
	if not warn.is_empty():
		out_txt = "⚠ %s" % warn
		out_col = Palette.AMBER_GLOW
	elif damaged > 0:
		out_txt = "⚠ RIGGING  ·  %d/%d HAULING · %d DAMAGED (50%%)  ·  %d spools" % [active, total, damaged, spools]
		out_col = Color("#ff8f70")
	elif total > 0:
		var latest := str(summary.get("last_delivery", "")).replace(" -> ", " to ")
		out_txt = "RIGGING  ·  %d/%d LIVE  ·  %d/min  ·  %d idle  ·  %d spools" % [active, total, rate, idle, spools]
		if not latest.is_empty():
			out_txt += "\nDelivered " + latest
		out_col = Color("#7be0b4")
	if not crew_warns.is_empty():
		var c_line := "⚠ %s" % crew_warns[0]
		out_txt = (out_txt + "\n" + c_line) if not out_txt.is_empty() else c_line
		out_col = Palette.AMBER_GLOW
	var sc_has_warn := sc_lines > 0 and sc_open < sc_lines and not str(skycar_summary.get("closed_reason", "")).is_empty()
	var compact_bits: Array[String] = []
	if not pw_warn.is_empty():
		var p_line := "⚠ %s" % pw_warn
		out_txt = (out_txt + "\n" + p_line) if not out_txt.is_empty() else p_line
		out_col = Palette.AMBER_GLOW
	elif pw_sources > 0:
		if engineering_details_open:
			var p_ok := "POWER  ·  %d/%d Tq  ·  %d source(s)" % [int(power_summary.get("demand", 0)), int(power_summary.get("supply", 0)), pw_sources]
			out_txt = (out_txt + "\n" + p_ok) if not out_txt.is_empty() else p_ok
		else:
			compact_bits.append("PWR %d/%d Tq" % [int(power_summary.get("demand", 0)), int(power_summary.get("supply", 0))])
		if warn.is_empty() and crew_warns.is_empty():
			out_col = Color("#7be0b4")
	if not ind_warn.is_empty():
		var i_line := "⚠ %s" % ind_warn
		out_txt = (out_txt + "\n" + i_line) if not out_txt.is_empty() else i_line
		out_col = Palette.AMBER_GLOW
	elif ind_cnt > 0:
		if engineering_details_open:
			var i_ok := "INDUSTRY  ·  %d/%d RUNNING" % [int(industry_summary.get("running", 0)), ind_cnt]
			out_txt = (out_txt + "\n" + i_ok) if not out_txt.is_empty() else i_ok
		else:
			compact_bits.append("IND %d/%d" % [int(industry_summary.get("running", 0)), ind_cnt])
		if warn.is_empty() and crew_warns.is_empty() and pw_warn.is_empty():
			out_col = Color("#7be0b4")
	if fr_inc > 0:
		if fr_hlt > 0:
			var f_warn := "⚠ FUNICULAR  ·  %s" % str(freight_summary.get("halted_reason", "HALTED"))
			out_txt = (out_txt + "\n" + f_warn) if not out_txt.is_empty() else f_warn
			out_col = Palette.AMBER_GLOW
		else:
			if engineering_details_open:
				var f_ok := "FREIGHT  ·  %d incline(s) · %d commissioned · %d deliv" % [fr_inc, int(freight_summary.get("commissioned", 0)), int(freight_summary.get("deliveries", 0))]
				out_txt = (out_txt + "\n" + f_ok) if not out_txt.is_empty() else f_ok
			else:
				compact_bits.append("FREIGHT %d" % fr_inc)
			if warn.is_empty() and crew_warns.is_empty() and pw_warn.is_empty() and ind_warn.is_empty():
				out_col = Color("#7be0b4")
	if sc_lines > 0:
		if sc_has_warn:
			var sc_warn := "⚠ SKYCAR  ·  %s" % str(skycar_summary.get("closed_reason", "CLOSED"))
			out_txt = (out_txt + "\n" + sc_warn) if not out_txt.is_empty() else sc_warn
			out_col = Palette.AMBER_GLOW
		else:
			if engineering_details_open:
				var sc_ok := "SKYCARS  ·  %d/%d OPEN · %d riding · %d trips · %d scrip" % [
					sc_open, sc_lines, int(skycar_summary.get("riding", 0)),
					int(skycar_summary.get("trips", 0)), int(skycar_summary.get("fares", 0)),
				]
				out_txt = (out_txt + "\n" + sc_ok) if not out_txt.is_empty() else sc_ok
			else:
				compact_bits.append("SKYCARS %d/%d (%d scrip)" % [sc_open, sc_lines, int(skycar_summary.get("fares", 0))])
			if warn.is_empty() and crew_warns.is_empty() and pw_warn.is_empty() and ind_warn.is_empty() and fr_hlt == 0:
				out_col = Color("#7be0b4")
	if gr_cnt > 0:
		if engineering_details_open:
			var gr_line := "ARCHIPELAGO  ·  %d/7 grown (max Lv %d · %d stalls)" % [
				gr_cnt, int(growth_summary.get("max_level", 0)), int(growth_summary.get("total_stalls", 0)),
			]
			out_txt = (out_txt + "\n" + gr_line) if not out_txt.is_empty() else gr_line
		else:
			compact_bits.append("ARCHIPELAGO %d/7 (Lv%d)" % [gr_cnt, int(growth_summary.get("max_level", 0))])
		if warn.is_empty() and crew_warns.is_empty() and pw_warn.is_empty() and ind_warn.is_empty() and fr_hlt == 0 and not sc_has_warn:
			out_col = Color("#7be0b4")
	if not compact_bits.is_empty():
		var c_join := " · ".join(compact_bits) + "  [~]"
		out_txt = (out_txt + "\n" + c_join) if not out_txt.is_empty() else c_join
	_set_lbl(logistics_badge, out_txt)
	_set_lbl_col(logistics_badge, out_col)

func update_ashore_satchel(on_foot: bool, pool: Dictionary, pool_label: String, spools: int, fuel_drums: int, hold_summary: String) -> void:
	if _satchel_box == null:
		return
	if _satchel_on_foot != on_foot:
		_satchel_on_foot = on_foot
		_satchel_box.visible = on_foot
		if _flight_dials_row != null:
			_flight_dials_row.visible = not on_foot
		if step_gauge != null:
			step_gauge.visible = not on_foot
		if _flight_bars_row != null:
			_flight_bars_row.visible = not on_foot
		if vs_value != null:
			vs_value.visible = not on_foot
		if hull_badge != null and on_foot:
			hull_badge.visible = false
	if not on_foot:
		return
	_set_lbl(_satchel_row1, "Wood %d  ·  Scrap %d  ·  Brass %d  ·  Planks %d" % [
		int(pool.get("driftwood", 0)), int(pool.get("scrap", 0)),
		int(pool.get("brass", 0)), int(pool.get("planks", 0)),
	])
	_set_lbl(_satchel_row2, "Rope %d  ·  Fit %d  ·  Spools %d  ·  Fuel %d" % [
		int(pool.get("rope", 0)), int(pool.get("fittings", 0)), spools, fuel_drums,
	])
	var hold_txt := "%s%s" % [pool_label, ("  ·  " + hold_summary) if not hold_summary.is_empty() else ""]
	_set_lbl(_satchel_hold, hold_txt)

func update_workshop_badges(hull_pct: float, outfit_tags: String, is_airship := false) -> void:
	var show_hull := (not is_airship) and (not _satchel_on_foot)
	if hull_badge.visible != show_hull:
		hull_badge.visible = show_hull
	if show_hull:
		var pct := roundi(hull_pct * 100.0)
		_set_lbl(hull_badge, "HULL %d%%" % pct)
		if pct < 55:
			_set_lbl_col(hull_badge, Color("#ff8f70"))
		elif pct < 80:
			_set_lbl_col(hull_badge, Palette.LANTERN)
		else:
			_set_lbl_col(hull_badge, Color("#9ec4b7"))
	var show_outfit := not is_airship and not outfit_tags.is_empty()
	if outfit_badge.visible != show_outfit:
		outfit_badge.visible = show_outfit
	if show_outfit:
		_set_lbl(outfit_badge, "FITTED  ·  " + outfit_tags)

func update_combat_hud(show_reticle: bool, target_name: String, target_hp_frac: float, gunner_label: String, harpoon_tethered: bool, safe_haven: bool) -> void:
	if reticle != null:
		var show_ret := show_reticle and hud_panel.visible and not _board_open
		if reticle.visible != show_ret:
			reticle.visible = show_ret
		if show_ret:
			reticle.set_target(target_name, target_hp_frac, harpoon_tethered)
	if weapons_badge != null:
		var show_wpn := show_reticle or harpoon_tethered or gunner_label != "UNSTAFFED"
		if weapons_badge.visible != show_wpn:
			weapons_badge.visible = show_wpn
		if show_wpn:
			var h_tag := "HARPOON LOCKED" if harpoon_tethered else "HARPOON [Shift]"
			var s_tag := "TRUCE LOCK" if safe_haven else "GUNS [Ctrl]"
			_set_lbl(weapons_badge, "%s · %s · %s" % [s_tag, h_tag, gunner_label])
			_set_lbl_col(weapons_badge, Palette.VERDIGRIS if safe_haven else (Palette.AMBER_GLOW if harpoon_tethered else Palette.BRASS_BRIGHT))

func update_landing_feedback(text: String, heavy: bool, shown: bool) -> void:
	var show_lf := shown and not text.is_empty()
	if landing_panel.visible != show_lf:
		landing_panel.visible = show_lf
	if not show_lf:
		return
	_set_lbl(landing_label, text)
	var tint := Palette.VERMILION.lightened(0.28) if heavy else Color("#8ee6bc")
	_set_lbl_col(landing_label, Color("#ffd6b8") if heavy else Color("#c9f7de"))
	var st := landing_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if st != null and st.border_color != tint:
		st.border_color = tint

func update_prompts(primary: Dictionary, secondary: Array, coach: String, dt: float) -> void:
	var show_coach := not coach.is_empty()
	if coach_panel.visible != show_coach:
		coach_panel.visible = show_coach
	if show_coach:
		_set_lbl(coach_label, coach)

	var items: Array = []
	if not primary.is_empty():
		items.append({"primary": true, "key": int(primary["key"]), "key_label": str(primary["key_label"]), "verb": str(primary["verb"])})
	for item in secondary:
		if items.size() >= 3:
			break
		items.append({"primary": false, "key": int(item["key"]), "key_label": str(item["key_label"]), "verb": str(item["verb"])})

	var sig := ""
	for item in items:
		sig += "%s|%d|%s|%s;" % [str(item["primary"]), item["key"], item["key_label"], item["verb"]]

	if sig != _last_pill_sig:
		_last_pill_sig = sig
		_pulse_time = 0.0
		_primary_btn = null
		for child in pills_row.get_children():
			pills_row.remove_child(child)
			child.queue_free()
		var est_px := 0.0
		for item in items:
			var t_s := "[%s]  %s" % [item["key_label"], item["verb"]]
			est_px += float(t_s.length()) * (8.6 if item["primary"] else 7.4) + 34.0
		var compact_fit := items.size() >= 2 and est_px > 600.0
		for item in items:
			var btn := Button.new()
			btn.text = "[%s]  %s" % [item["key_label"], item["verb"]]
			btn.focus_mode = Control.FOCUS_NONE
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			if compact_fit:
				btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				btn.size_flags_stretch_ratio = 2.25 if item["primary"] else 1.0
				btn.clip_text = true
				btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			btn.add_theme_font_size_override("font_size", 14 if (item["primary"] and not compact_fit) else (13 if item["primary"] else 11))
			btn.add_theme_color_override("font_color", Palette.LANTERN if item["primary"] else Palette.SAIL)
			btn.add_theme_color_override("font_hover_color", Color("#fff2d4"))
			btn.add_theme_color_override("font_pressed_color", Palette.LANTERN)
			btn.add_theme_stylebox_override("normal", _primary_normal.duplicate() if item["primary"] else _secondary_normal)
			btn.add_theme_stylebox_override("hover", _primary_hover if item["primary"] else _secondary_hover)
			btn.add_theme_stylebox_override("pressed", _primary_hover if item["primary"] else _secondary_hover)
			var key_code: int = item["key"]
			btn.pressed.connect(func() -> void: action_requested.emit(key_code))
			pills_row.add_child(btn)
			if item["primary"]:
				_primary_btn = btn
	elif _primary_btn != null and is_instance_valid(_primary_btn):
		_pulse_time += dt
		var style := _primary_btn.get_theme_stylebox("normal") as StyleBoxFlat
		if style != null:
			var glow := 0.5 + 0.5 * sin(_pulse_time * 4.2)
			style.border_color = Palette.LANTERN.lerp(Color("#fff1cc"), glow * 0.45)

	pills_row.visible = not items.is_empty()

class _CompassTape extends Control:
	const PaletteRef = preload("res://game/palette.gd")
	const CARDINALS := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
	var heading := 0.0
	var target_bearing := 0.0
	var show_target := false

	func set_state(yaw_rad: float, bearing_rad: float, has_target: bool) -> void:
		var next_h := fposmod(rad_to_deg(yaw_rad), 360.0)
		if absf(wrapf(next_h - heading, -180.0, 180.0)) < 0.08 and absf(bearing_rad - target_bearing) < 0.002 and has_target == show_target:
			return
		heading = next_h
		target_bearing = bearing_rad
		show_target = has_target
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var cx := w * 0.5
		var half_fov := 68.0
		var font := ThemeDB.fallback_font
		draw_line(Vector2(0, h - 2), Vector2(w, h - 2), PaletteRef.BRASS_DIM, 1.5)
		for step in range(-75, 76, 5):
			var deg := fposmod(roundf(heading / 5.0) * 5.0 + float(step), 360.0)
			var delta := wrapf(deg - heading, -180.0, 180.0)
			if absf(delta) > half_fov:
				continue
			var x := cx + (delta / half_fov) * (cx - 10.0)
			var ideg := int(roundf(deg)) % 360
			var major := ideg % 45 == 0
			var mid := ideg % 15 == 0
			var tick_h := 8.5 if major else (5.0 if mid else 3.0)
			draw_line(Vector2(x, h - 2), Vector2(x, h - 2 - tick_h), PaletteRef.BRASS if major else Color(PaletteRef.BRASS_DIM, 0.72), 1.6 if major else 1.0)
			if CARDINALS.has(ideg):
				var txt: String = CARDINALS[ideg]
				var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
				draw_string(font, Vector2(x - tw * 0.5, 11.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, PaletteRef.PARCHMENT if ideg % 90 == 0 else PaletteRef.BRASS)
		# Center riveted brass lubber triangle
		draw_colored_polygon(PackedVector2Array([Vector2(cx, h - 1), Vector2(cx - 4.5, h - 7.5), Vector2(cx + 4.5, h - 7.5)]), PaletteRef.BRASS_BRIGHT)
		if show_target:
			var rel_deg := rad_to_deg(target_bearing)
			var clamped := clampf(rel_deg, -half_fov, half_fov)
			var tx := cx + (clamped / half_fov) * (cx - 10.0)
			if absf(rel_deg) > half_fov:
				var dir := 1.0 if rel_deg > 0.0 else -1.0
				draw_colored_polygon(PackedVector2Array([
					Vector2(tx + dir * 4.0, h * 0.5),
					Vector2(tx - dir * 3.0, h * 0.5 - 5.0),
					Vector2(tx - dir * 3.0, h * 0.5 + 5.0),
				]), PaletteRef.LANTERN)
			else:
				draw_colored_polygon(PackedVector2Array([
					Vector2(tx, 3.0),
					Vector2(tx + 5.5, 9.5),
					Vector2(tx, 16.0),
					Vector2(tx - 5.5, 9.5),
				]), PaletteRef.LANTERN)

class _StepGauge extends Control:
	const PaletteRef = preload("res://game/palette.gd")
	var speed := 0.0
	var stepping := false
	var airship := false

	func set_state(speed_mps: float, on_step: bool, is_airship: bool) -> void:
		if absf(speed_mps - speed) < 0.02 and on_step == stepping and is_airship == airship:
			return
		speed = speed_mps
		stepping = on_step
		airship = is_airship
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var bar_y := 3.0
		var bar_h := 8.0
		# Recessed dark-glass sight-tube well
		draw_rect(Rect2(0, bar_y, w, bar_h), Color("#090c10", 0.98), true)
		var max_spd := 30.0 if airship else 62.0
		if not airship:
			var step_x0 := (16.0 / max_spd) * w
			var step_x1 := (28.0 / max_spd) * w
			draw_rect(Rect2(step_x0, bar_y + 1.0, step_x1 - step_x0, bar_h - 2.0), Color(PaletteRef.VERDIGRIS, 0.45), true)
		var fill := clampf(absf(speed) / max_spd, 0.0, 1.0)
		var fill_col := PaletteRef.AMBER_GLOW if stepping else (Color("#8cc4d8") if airship else PaletteRef.BRASS_BRIGHT)
		if fill > 0.005:
			draw_rect(Rect2(1.0, bar_y + 1.0, maxf(0.0, fill * w - 2.0), bar_h - 2.0), fill_col, true)
			# Crisp top glass specular highlight strip across gauge fluid
			draw_line(Vector2(2.0, bar_y + 2.0), Vector2(maxf(2.0, fill * w - 2.0), bar_y + 2.0), Color(1.0, 0.98, 0.90, 0.48), 1.2)
		# Engraved brass instrument ticks & brass bezel end-caps
		for t in range(1, 6):
			var tx := w * float(t) / 6.0
			draw_line(Vector2(tx, bar_y), Vector2(tx, bar_y + bar_h), Color(PaletteRef.IRON_DARK, 0.78), 1.0)
		draw_line(Vector2(0, bar_y), Vector2(w, bar_y), PaletteRef.BRASS_DIM, 1.2)
		draw_line(Vector2(0, bar_y + bar_h), Vector2(w, bar_y + bar_h), PaletteRef.BRASS_BRIGHT, 1.2)
		draw_rect(Rect2(0, bar_y, 3.0, bar_h), PaletteRef.BRASS, true)
		draw_rect(Rect2(w - 3.0, bar_y, 3.0, bar_h), PaletteRef.BRASS, true)

class _AnalogDial extends Control:
	const PaletteRef = preload("res://game/palette.gd")
	var tag := ""
	var needle_col := Color.WHITE
	var frac := 0.0

	func _init(lbl: String, col: Color) -> void:
		tag = lbl
		needle_col = col

	func set_fraction(f: float, col: Color) -> void:
		var nf := clampf(f, 0.0, 1.0)
		if absf(nf - frac) < 0.0015 and col == needle_col:
			return
		frac = nf
		needle_col = col
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.48
		# Outer forged-shadow drop ring + machined burnished brass bezel
		draw_circle(c + Vector2(0, 2.0), r + 1.0, Color(0.02, 0.03, 0.04, 0.65))
		draw_circle(c, r, PaletteRef.BRASS_DIM)
		draw_arc(c, r - 0.6, PI * 0.85, PI * 2.15, 22, PaletteRef.BRASS_BRIGHT, 1.8)
		# Deep recessed enamelled black dial well
		draw_circle(c, r - 2.6, Color("#0a0e14", 0.98))
		draw_arc(c, r - 3.0, 0.0, TAU, 24, Color(0.03, 0.04, 0.06, 0.9), 1.4)
		# Engraved brass dial ticks along 240-degree sweep
		var a0 := deg_to_rad(145.0)
		var sweep := deg_to_rad(250.0)
		for i in 9:
			var ang := a0 + sweep * (float(i) / 8.0)
			var dir := Vector2(cos(ang), sin(ang))
			var inner := r - (7.0 if i % 2 == 0 else 5.2)
			draw_line(c + dir * inner, c + dir * (r - 3.4), PaletteRef.BRASS if i % 2 == 0 else PaletteRef.BRASS_DIM, 1.2 if i % 2 == 0 else 0.9)
		# Glowing analog brass needle pivoting cleanly from center boss
		var nang := a0 + sweep * frac
		var ndir := Vector2(cos(nang), sin(nang))
		draw_line(c - ndir * 3.0, c + ndir * (r - 5.5), needle_col, 2.0)
		draw_circle(c, 3.0, PaletteRef.BRASS_BRIGHT)
		draw_circle(c, 1.4, Color("#1a1510"))
		# Curved glass-dome top-left specular glare reflection!
		draw_arc(c, r - 5.0, deg_to_rad(205.0), deg_to_rad(275.0), 12, Color(1.0, 0.98, 0.92, 0.28), 1.8)
		var font := ThemeDB.fallback_font
		var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		draw_string(font, Vector2(c.x - tw * 0.5, c.y + r * 0.62), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, PaletteRef.PARCHMENT_DIM)

class _MetricBar extends VBoxContainer:
	var caption: Label
	var bar: _FillBar

	func _init(label_text: String, tint: Color) -> void:
		add_theme_constant_override("separation", 2)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption = Label.new()
		caption.text = label_text
		caption.add_theme_color_override("font_color", Color("#b8d2c6"))
		caption.add_theme_font_size_override("font_size", 11)
		add_child(caption)
		bar = _FillBar.new()
		bar.custom_minimum_size = Vector2(96, 7)
		bar.fill_color = tint
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bar)

	func set_value(tag: String, ratio: float, readout: String, tint: Color) -> void:
		var next_txt := "%s  %s" % [tag, readout]
		if caption.text != next_txt:
			caption.text = next_txt
		var nr := clampf(ratio, 0.0, 1.0)
		if absf(nr - bar.ratio) >= 0.0015 or bar.fill_color != tint:
			bar.fill_color = tint
			bar.ratio = nr
			bar.queue_redraw()

class _FillBar extends Control:
	var ratio := 0.0
	var fill_color := Color.WHITE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#080b10", 0.98), true)
		if ratio > 0.005:
			var fw := maxf(0.0, size.x * ratio - 2.0)
			draw_rect(Rect2(Vector2(1.0, 1.0), Vector2(fw, size.y - 2.0)), fill_color, true)
			draw_line(Vector2(1.5, 2.0), Vector2(1.5 + fw, 2.0), Color(1.0, 0.98, 0.90, 0.44), 1.0)
		draw_line(Vector2(0, 0), Vector2(size.x, 0), Color(0.03, 0.04, 0.06, 0.95), 1.2)
		draw_rect(Rect2(Vector2.ZERO, size), Palette.BRASS_DIM, false, 1.0)

class _BrassReticle extends Control:
	const PaletteRef = preload("res://game/palette.gd")
	var t_name := ""
	var t_hp := 1.0
	var tethered := false

	func set_target(nm: String, hp_f: float, is_tether: bool) -> void:
		var nf := clampf(hp_f, 0.0, 1.0)
		if nm == t_name and absf(nf - t_hp) < 0.002 and is_tether == tethered:
			return
		t_name = nm
		t_hp = nf
		tethered = is_tether
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var col := PaletteRef.AMBER_GLOW if tethered else PaletteRef.BRASS_BRIGHT
		draw_arc(c, 22.0, 0.0, TAU, 32, Color(col, 0.85), 1.6)
		draw_line(c + Vector2(-32, 0), c + Vector2(-12, 0), col, 1.6)
		draw_line(c + Vector2(12, 0), c + Vector2(32, 0), col, 1.6)
		draw_line(c + Vector2(0, -32), c + Vector2(0, -12), col, 1.6)
		draw_line(c + Vector2(0, 12), c + Vector2(0, 32), col, 1.6)
		draw_circle(c, 2.2, PaletteRef.CRIMSON.lightened(0.2))
		if not t_name.is_empty():
			var font := ThemeDB.fallback_font
			var txt := t_name + (" [HARPOONED]" if tethered else "")
			var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(font, c + Vector2(-tw * 0.5, 42.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)
			draw_rect(Rect2(c + Vector2(-42, 48), Vector2(84, 5)), Color(PaletteRef.IRON_DARK, 0.9), true)
			draw_rect(Rect2(c + Vector2(-42, 48), Vector2(84.0 * t_hp, 5)), PaletteRef.CRIMSON.lightened(0.18), true)
			draw_rect(Rect2(c + Vector2(-42, 48), Vector2(84, 5)), PaletteRef.BRASS_DIM, false, 1.0)
