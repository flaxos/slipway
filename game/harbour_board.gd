extends PanelContainer

signal action_requested(key_code: int)

const Palette = preload("res://game/palette.gd")

var heading: Label
var intro: Label
var rows: Array[Button] = []
var footer: Label
var quick_bar: HFlowContainer

var row_keys: Array[int] = []
var selected_index := -1
var _row_normal: StyleBoxFlat
var _row_hover: StyleBoxFlat
var _row_pressed: StyleBoxFlat
var _row_selected: StyleBoxFlat
var _row_info: StyleBoxFlat
var _pill_normal: StyleBoxFlat
var _pill_hover: StyleBoxFlat
var _pill_pressed: StyleBoxFlat

func _ready() -> void:
	position = Vector2(24, 136)
	custom_minimum_size = Vector2(588, 0)
	var border := StyleBoxFlat.new()
	border.bg_color = Color(Palette.INK, 0.96)
	border.border_color = Color("#7fa89b")
	border.set_border_width_all(1)
	border.border_width_top = 3
	border.border_color = Palette.LANTERN.lerp(Color("#7fa89b"), 0.35)
	border.set_corner_radius_all(12)
	border.content_margin_left = 20
	border.content_margin_right = 20
	border.content_margin_top = 14
	border.content_margin_bottom = 14
	add_theme_stylebox_override("panel", border)
	_build_styles()
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6)
	add_child(stack)
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 12)
	stack.add_child(header_row)
	heading = _make_label(header_row, 21, Palette.LANTERN)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close_btn := _make_pill("Esc · Close", KEY_ESCAPE)
	header_row.add_child(close_btn)
	intro = _make_label(stack, 14, Color("#cfe2d7"))
	intro.custom_minimum_size.x = 548
	stack.add_child(HSeparator.new())
	for i in 8:
		var btn := _make_row_button(i)
		stack.add_child(btn)
		rows.append(btn)
		row_keys.append(0)
	stack.add_child(HSeparator.new())
	quick_bar = HFlowContainer.new()
	quick_bar.add_theme_constant_override("h_separation", 8)
	quick_bar.add_theme_constant_override("v_separation", 6)
	quick_bar.visible = false
	stack.add_child(quick_bar)
	footer = _make_label(stack, 13, Color("#9fc4b3"))
	footer.custom_minimum_size.x = 548
	hide()

func _build_styles() -> void:
	_row_normal = _style(Color("#1f4445", 0.92), Color("#5e877e", 0.72), 1, 8, 12, 7)
	_row_hover = _style(Color("#2a5757", 0.98), Palette.LANTERN, 1, 8, 12, 7)
	_row_hover.border_width_left = 4
	_row_pressed = _style(Color("#346966", 1.0), Palette.LANTERN, 2, 8, 12, 7)
	_row_selected = _style(Color("#275354", 0.96), Palette.LANTERN, 1, 8, 12, 7)
	_row_selected.border_width_left = 4
	_row_info = _style(Color(Palette.INK, 0.35), Color("#466963", 0.35), 0, 6, 8, 4)
	_pill_normal = _style(Color("#204748", 0.95), Color("#7ca599", 0.85), 1, 7, 11, 5)
	_pill_hover = _style(Color("#2f605f", 1.0), Palette.LANTERN, 1, 7, 11, 5)
	_pill_pressed = _style(Color("#3a726d", 1.0), Palette.LANTERN, 2, 7, 11, 5)

func _style(bg: Color, border: Color, width: int, radius: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	box.content_margin_left = pad_x
	box.content_margin_right = pad_x
	box.content_margin_top = pad_y
	box.content_margin_bottom = pad_y
	return box

func _make_label(parent: Control, size: int, color: Color) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _make_row_button(index: int) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size.x = 548
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 14)
	btn.pressed.connect(func() -> void:
		if index < row_keys.size() and row_keys[index] != 0:
			action_requested.emit(row_keys[index])
	)
	return btn

func _make_pill(caption: String, key_code: int) -> Button:
	var pill := Button.new()
	pill.text = caption
	pill.focus_mode = Control.FOCUS_NONE
	pill.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pill.add_theme_font_size_override("font_size", 13)
	pill.add_theme_color_override("font_color", Palette.SAIL)
	pill.add_theme_color_override("font_hover_color", Palette.LANTERN)
	pill.add_theme_color_override("font_pressed_color", Palette.LANTERN)
	pill.add_theme_stylebox_override("normal", _pill_normal)
	pill.add_theme_stylebox_override("hover", _pill_hover)
	pill.add_theme_stylebox_override("pressed", _pill_pressed)
	pill.pressed.connect(func() -> void: action_requested.emit(key_code))
	return pill

static func infer_key_from_text(listing: String) -> int:
	var trimmed := listing.strip_edges()
	if trimmed.begins_with("1  ") and not trimmed.ends_with("Unavailable") and not trimmed.ends_with("In transit"):
		return KEY_1
	if trimmed.begins_with("2  ") and not trimmed.ends_with("Unavailable") and not trimmed.ends_with("In transit") and not trimmed.ends_with("Needs Albatross"):
		return KEY_2
	if trimmed.begins_with("3  "):
		return KEY_3
	if trimmed.begins_with("4  "):
		return KEY_4
	if trimmed.begins_with("5  ") and not trimmed.ends_with("Returned") and not trimmed.ends_with("En route") and not trimmed.ends_with("after mast"):
		return KEY_5
	if trimmed.begins_with("6  "):
		return KEY_6
	if trimmed.begins_with("7  "):
		return KEY_7
	if trimmed.begins_with("8  "):
		return KEY_8
	if trimmed.contains("Enter or F  Accept"):
		return KEY_ENTER
	return 0

func present(title: String, summary: String, listings: Array[String], hint: String, actions: Array = [], quick_actions: Array = []) -> void:
	if heading.text != title:
		selected_index = -1
	heading.text = title
	intro.text = summary
	var any_actionable := false
	for i in rows.size():
		var btn := rows[i]
		btn.visible = i < listings.size()
		if not btn.visible:
			row_keys[i] = 0
			continue
		btn.text = listings[i]
		var code: int = int(actions[i]) if i < actions.size() else infer_key_from_text(listings[i])
		row_keys[i] = code
		var actionable := code != 0
		any_actionable = any_actionable or actionable
		btn.disabled = not actionable
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if actionable else Control.CURSOR_ARROW
	if not any_actionable:
		selected_index = -1
	elif selected_index < 0 or selected_index >= rows.size() or not rows[selected_index].visible or row_keys[selected_index] == 0:
		selected_index = -1
		for i in rows.size():
			if rows[i].visible and row_keys[i] != 0:
				selected_index = i
				break
	_apply_row_styles()
	_rebuild_quick_bar(quick_actions)
	footer.text = hint
	size = Vector2(custom_minimum_size.x, 0)
	call_deferred("_fit_height")

func _fit_height() -> void:
	size = Vector2(custom_minimum_size.x, get_combined_minimum_size().y)

func _apply_row_styles() -> void:
	for i in rows.size():
		if not rows[i].visible:
			continue
		var btn := rows[i]
		var actionable := row_keys[i] != 0
		if actionable:
			var base := _row_selected if i == selected_index else _row_normal
			btn.add_theme_stylebox_override("normal", base)
			btn.add_theme_stylebox_override("hover", _row_hover)
			btn.add_theme_stylebox_override("pressed", _row_pressed)
			btn.add_theme_stylebox_override("disabled", _row_info)
			btn.add_theme_color_override("font_color", Palette.LANTERN if i == selected_index else Palette.SAIL)
			btn.add_theme_color_override("font_hover_color", Palette.LANTERN)
			btn.add_theme_color_override("font_pressed_color", Palette.LANTERN)
		else:
			btn.add_theme_stylebox_override("normal", _row_info)
			btn.add_theme_stylebox_override("hover", _row_info)
			btn.add_theme_stylebox_override("pressed", _row_info)
			btn.add_theme_stylebox_override("disabled", _row_info)
			btn.add_theme_color_override("font_disabled_color", Color("#c7dad0"))

func _rebuild_quick_bar(quick_actions: Array) -> void:
	var signature := ""
	for item in quick_actions:
		signature += "%s:%d|" % [str(item.get("label", "")), int(item.get("key", 0))]
	if quick_bar.get_meta("sig", "") == signature:
		quick_bar.visible = not quick_actions.is_empty()
		return
	quick_bar.set_meta("sig", signature)
	for child in quick_bar.get_children():
		quick_bar.remove_child(child)
		child.queue_free()
	for item in quick_actions:
		quick_bar.add_child(_make_pill(str(item.get("label", "")), int(item.get("key", 0))))
	quick_bar.visible = not quick_actions.is_empty()

func move_selection(delta: int) -> bool:
	var candidates: Array[int] = []
	for i in rows.size():
		if rows[i].visible and row_keys[i] != 0:
			candidates.append(i)
	if candidates.is_empty():
		return false
	var pos := candidates.find(selected_index)
	if pos < 0:
		selected_index = candidates[0] if delta >= 0 else candidates[candidates.size() - 1]
	else:
		selected_index = candidates[posmod(pos + delta, candidates.size())]
	_apply_row_styles()
	return true

func selected_key() -> int:
	if selected_index >= 0 and selected_index < row_keys.size() and rows[selected_index].visible:
		return row_keys[selected_index]
	return 0
