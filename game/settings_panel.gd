extends PanelContainer
## Milestone R7 · Forged Brass & Riveted Iron Controls, Axis Inversion & Keybinding Overlay (F1).
## Gives players instant axis flipping (Pitch, Turn/Yaw, Throttle, W/S<->Up/Down swap, Mouse Yoke),
## analog sensitivity & camera shake tuning, 3 one-click flight presets, and interactive key rebinding.

signal settings_changed()
signal peaceful_toggled(enabled: bool)
signal boss_toggled(enabled: bool)
signal close_requested()

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")
const ControlSettings = preload("res://game/control_settings.gd")

var _settings: ControlSettings
var _listening_action := ""

var status_label: Label
var toggle_buttons: Dictionary = {}
var slider_labels: Dictionary = {}
var bind_buttons: Dictionary = {}
var quality_button: Button
var peaceful_button: Button
var boss_button: Button

var _plate_off: StyleBoxFlat
var _plate_on: StyleBoxFlat
var _plate_hover: StyleBoxFlat
var _plate_listen: StyleBoxFlat

func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -465
	offset_right = 465
	offset_top = -296
	offset_bottom = 296
	mouse_filter = Control.MOUSE_FILTER_STOP

	add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 16, 11, true))
	_plate_off = UiCraft.make_plate_style(Color(Palette.IRON_PANEL, 0.96), Palette.BRASS_DIM, 8, 3, false, false)
	_plate_on = UiCraft.make_plate_style(Color("#25453d", 0.98), Palette.VERDIGRIS, 8, 3, true, false)
	_plate_hover = UiCraft.make_plate_style(Color(Palette.WALNUT, 0.99), Palette.BRASS_BRIGHT, 8, 3, false, false)
	_plate_listen = UiCraft.make_plate_style(Color("#54331d", 1.0), Palette.AMBER_GLOW, 8, 3, true, true)

	var root_col := VBoxContainer.new()
	root_col.add_theme_constant_override("separation", 6)
	add_child(root_col)

	# Header + Preset Quick Bar
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	root_col.add_child(head)

	var title := _lbl(head, "COCKPIT CONTROLS & AXIS CUSTOMISATION", 16, Palette.BRASS_BRIGHT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_add_preset_btn(head, "Classic", "classic")
	_add_preset_btn(head, "Flight Sim (W/S Pitch)", "flight_sim")
	_add_preset_btn(head, "Mouse Yoke", "mouse_yoke")
	var reset_b := _make_btn("Reset")
	reset_b.pressed.connect(_on_reset)
	head.add_child(reset_b)
	var close_b := _make_btn("F1 / Esc · Close")
	close_b.pressed.connect(func() -> void: close_requested.emit())
	head.add_child(close_b)

	status_label = _lbl(root_col, "Flip any flight axis, swap W/S & ↑/↓, tune sensitivity, or click any key plate to rebind live.", 12, Color("#b9d8cb"))

	# Split body: Left = Axes & Flight Feel, Right = Custom Key Bindings
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_col.add_child(body)

	# LEFT PANEL: Axes, Swaps & Analog Feel
	var left_frame := PanelContainer.new()
	left_frame.custom_minimum_size = Vector2(360, 0)
	left_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_frame.add_theme_stylebox_override("panel", UiCraft.make_recessed_style(10, 8, Palette.BRASS_DIM))
	body.add_child(left_frame)
	var left_scroll := ScrollContainer.new()
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_frame.add_child(left_scroll)
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 5)
	left_scroll.add_child(left_col)

	_lbl(left_col, "AXES & YOKE ORIENTATION", 12, Palette.BRASS_BRIGHT)
	_add_toggle(left_col, "invert_pitch", "Flip Pitch Axis (Invert ↑/↓ Nose)")
	_add_toggle(left_col, "invert_yaw", "Flip Turn / Yaw Axis (Invert A/D)")
	_add_toggle(left_col, "invert_throttle", "Flip Throttle Axis (Invert W/S)")
	_add_toggle(left_col, "swap_pitch_throttle", "Swap W/S ↔ ↑/↓ (W/S Controls Pitch)")
	_add_toggle(left_col, "mouse_flight", "Mouse Yoke Steering (Move Cursor to Fly)")
	_add_toggle(left_col, "invert_mouse_y", "Flip Mouse Y Pitch")

	left_col.add_child(HSeparator.new())
	_lbl(left_col, "ANALOG SENSITIVITY & FEEL", 12, Palette.BRASS_BRIGHT)
	_add_stepper(left_col, "pitch_sensitivity", "Pitch Sensitivity", 0.5, 1.8, 0.1)
	_add_stepper(left_col, "turn_sensitivity", "Turn Sensitivity", 0.5, 1.8, 0.1)
	_add_stepper(left_col, "camera_shake", "Cockpit Shake", 0.0, 1.0, 0.2)
	quality_button = _make_btn("Quality: High (Forward+ NPR)")
	quality_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	quality_button.pressed.connect(func() -> void:
		if _settings == null:
			return
		_listening_action = ""
		_settings.graphics_preset = "low" if _settings.graphics_preset == "high" else "high"
		status_label.text = "Quality set to %s (launch with ./play.sh --low for OpenGL Compatibility)." % _settings.graphics_preset.to_upper()
		sync_from(_settings)
		settings_changed.emit()
	)
	left_col.add_child(quality_button)

	peaceful_button = _make_btn("[OFF]  Peaceful Harbour (Disable Raids)")
	peaceful_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	peaceful_button.pressed.connect(func() -> void:
		var next_p: bool = not _peaceful_flag
		sync_peaceful(next_p)
		status_label.text = "Peaceful Harbour %s — pirate raids %s." % ["ENABLED" if next_p else "DISABLED", "paused" if next_p else "active"]
		peaceful_toggled.emit(next_p)
	)
	left_col.add_child(peaceful_button)

	boss_button = _make_btn("[OFF]  ★ Boss Mode [F8] (Free Build & Blueprints)")
	boss_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	boss_button.pressed.connect(func() -> void:
		var next_b: bool = not _boss_flag
		sync_boss(next_b)
		status_label.text = "Boss Mode %s — %s." % ["ENABLED [F8]" if next_b else "DISABLED", "free build & all blueprints unlocked (use Esc -> Boss Supply Crate for +stock/scrip)" if next_b else "standard costs & blueprints active"]
		boss_toggled.emit(next_b)
	)
	left_col.add_child(boss_button)

	# RIGHT PANEL: 14 Customisable Key Bindings in a crisp 2-column riveted grid
	var right_frame := PanelContainer.new()
	right_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_frame.add_theme_stylebox_override("panel", UiCraft.make_recessed_style(12, 10, Palette.BRASS_DIM))
	body.add_child(right_frame)
	var right_col := VBoxContainer.new()
	right_col.add_theme_constant_override("separation", 8)
	right_frame.add_child(right_col)

	_lbl(right_col, "CUSTOM KEY BINDINGS (CLICK ANY PLATE, THEN PRESS NEW KEY)", 12, Palette.BRASS_BRIGHT)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_col.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 5)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)

	for d in ControlSettings.ACTION_DEFS:
		var aid := str(d["id"])
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 6)
		grid.add_child(row)
		var nm := _lbl(row, str(d["label"]), 11, Palette.PARCHMENT)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var kb := _make_btn(ControlSettings.key_label(int(d["default"])))
		kb.custom_minimum_size = Vector2(68, 28)
		kb.pressed.connect(func() -> void: _start_rebind(aid))
		row.add_child(kb)
		bind_buttons[aid] = kb

	hide()

func _lbl(parent: Control, txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l

func _make_btn(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_color_override("font_color", Palette.PARCHMENT)
	b.add_theme_color_override("font_hover_color", Palette.BRASS_BRIGHT)
	b.add_theme_stylebox_override("normal", _plate_off)
	b.add_theme_stylebox_override("hover", _plate_hover)
	b.add_theme_stylebox_override("pressed", _plate_listen)
	return b

func _add_preset_btn(parent: Control, label: String, pid: String) -> void:
	var b := _make_btn(label)
	b.pressed.connect(func() -> void:
		if _settings == null:
			return
		_listening_action = ""
		status_label.text = _settings.apply_preset(pid)
		sync_from(_settings)
		settings_changed.emit()
	)
	parent.add_child(b)

func _add_toggle(parent: Control, prop: String, caption: String) -> void:
	var b := _make_btn(caption)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(func() -> void:
		if _settings == null:
			return
		_listening_action = ""
		var cur := bool(_settings.get(prop))
		_settings.set(prop, not cur)
		status_label.text = "%s: %s" % [caption, "ON" if not cur else "OFF"]
		sync_from(_settings)
		settings_changed.emit()
	)
	parent.add_child(b)
	toggle_buttons[prop] = {"btn": b, "caption": caption}

func _add_stepper(parent: Control, prop: String, caption: String, lo: float, hi: float, step_v: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var lbl := _lbl(row, caption, 11, Palette.PARCHMENT)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var minus := _make_btn("−")
	minus.custom_minimum_size = Vector2(30, 26)
	minus.pressed.connect(func() -> void:
		if _settings == null:
			return
		var nv := snappedf(clampf(float(_settings.get(prop)) - step_v, lo, hi), 0.05)
		_settings.set(prop, nv)
		sync_from(_settings)
		settings_changed.emit()
	)
	row.add_child(minus)
	var val_lbl := _lbl(row, "100%", 11, Palette.BRASS_BRIGHT)
	val_lbl.custom_minimum_size = Vector2(48, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var plus := _make_btn("+")
	plus.custom_minimum_size = Vector2(30, 26)
	plus.pressed.connect(func() -> void:
		if _settings == null:
			return
		var nv := snappedf(clampf(float(_settings.get(prop)) + step_v, lo, hi), 0.05)
		_settings.set(prop, nv)
		sync_from(_settings)
		settings_changed.emit()
	)
	row.add_child(plus)
	slider_labels[prop] = val_lbl

func _on_reset() -> void:
	if _settings == null:
		return
	_listening_action = ""
	_settings.reset_defaults()
	status_label.text = "Restored default Slipway Classic controls & un-flipped axes."
	sync_from(_settings)
	settings_changed.emit()

func _start_rebind(action_id: String) -> void:
	_listening_action = action_id
	status_label.text = "Listening for new key for '%s' — press any key (Esc cancels)..." % action_id
	sync_from(_settings)

func is_listening() -> bool:
	return not _listening_action.is_empty()

func capture_key(key_code: int) -> bool:
	if _listening_action.is_empty() or _settings == null:
		return false
	if key_code == KEY_ESCAPE:
		_listening_action = ""
		status_label.text = "Key rebind cancelled."
		sync_from(_settings)
		return true
	if _settings.set_binding(_listening_action, key_code):
		status_label.text = "Bound '%s' → [%s] (saved automatically)." % [_listening_action, ControlSettings.key_label(key_code)]
		_listening_action = ""
		sync_from(_settings)
		settings_changed.emit()
		return true
	return false

func _input(event: InputEvent) -> void:
	if not visible or _listening_action.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		var code := kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
		if capture_key(code):
			get_viewport().set_input_as_handled()

func sync_from(settings: ControlSettings) -> void:
	_settings = settings
	if _settings == null:
		return
	for prop in toggle_buttons:
		var entry: Dictionary = toggle_buttons[prop]
		var btn: Button = entry["btn"]
		var on := bool(_settings.get(prop))
		btn.text = "[%s]  %s" % ["ON " if on else "OFF", str(entry["caption"])]
		btn.add_theme_stylebox_override("normal", _plate_on if on else _plate_off)
		btn.add_theme_color_override("font_color", Color("#b8f5dc") if on else Palette.PARCHMENT)
	for prop in slider_labels:
		var lbl: Label = slider_labels[prop]
		var v := float(_settings.get(prop))
		lbl.text = "%d%%" % roundi(v * 100.0)
	for aid_v in bind_buttons:
		var aid: String = str(aid_v)
		var kb: Button = bind_buttons[aid]
		var listening: bool = aid == _listening_action
		kb.text = "PRESS..." if listening else ControlSettings.key_label(_settings.key_for(aid))
		kb.add_theme_stylebox_override("normal", _plate_listen if listening else _plate_off)
		kb.add_theme_color_override("font_color", Palette.AMBER_GLOW if listening else Palette.BRASS_BRIGHT)
	if quality_button != null:
		var is_low: bool = _settings.graphics_preset == "low"
		quality_button.text = "[LOW ]  Quality Preset (Simple / Compat)" if is_low else "[HIGH]  Quality Preset (Forward+ NPR)"
		quality_button.add_theme_stylebox_override("normal", _plate_off if is_low else _plate_on)
		quality_button.add_theme_color_override("font_color", Palette.PARCHMENT if is_low else Color("#b8f5dc"))

var _peaceful_flag := false
var _boss_flag := false

func sync_peaceful(enabled: bool) -> void:
	_peaceful_flag = enabled
	if peaceful_button != null:
		peaceful_button.text = "[ON ]  Peaceful Harbour (Raids Disabled)" if enabled else "[OFF]  Peaceful Harbour (Raids Enabled)"
		peaceful_button.add_theme_stylebox_override("normal", _plate_on if enabled else _plate_off)
		peaceful_button.add_theme_color_override("font_color", Color("#b8f5dc") if enabled else Palette.PARCHMENT)

func sync_boss(enabled: bool) -> void:
	_boss_flag = enabled
	if boss_button != null:
		boss_button.text = "[ON ]  ★ Boss Mode [F8] (Free Build & Blueprints)" if enabled else "[OFF]  ★ Boss Mode [F8] (Free Build & Blueprints)"
		boss_button.add_theme_stylebox_override("normal", _plate_listen if enabled else _plate_off)
		boss_button.add_theme_color_override("font_color", Palette.AMBER_GLOW if enabled else Palette.PARCHMENT)
