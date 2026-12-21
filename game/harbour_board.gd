extends PanelContainer

const Palette = preload("res://game/palette.gd")
var heading: Label
var intro: Label
var rows: Array[Label] = []
var footer: Label

func _ready() -> void:
	position = Vector2(28, 195)
	custom_minimum_size.x = 622
	var border := StyleBoxFlat.new()
	border.bg_color = Color(Palette.INK, 0.98)
	border.border_color = Color("#84aa9d")
	border.set_border_width_all(1)
	border.set_corner_radius_all(12)
	border.content_margin_left = 22
	border.content_margin_right = 22
	border.content_margin_top = 17
	border.content_margin_bottom = 17
	add_theme_stylebox_override("panel", border)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 7)
	add_child(stack)
	heading = make_label(stack, 24, Palette.LANTERN)
	intro = make_label(stack, 16, Palette.SAIL)
	stack.add_child(HSeparator.new())
	for i in 8:
		rows.append(make_label(stack, 16, Palette.SAIL))
	stack.add_child(HSeparator.new())
	footer = make_label(stack, 15, Color("#adcfbc"))
	hide()

func make_label(parent: VBoxContainer, size: int, color: Color) -> Label:
	var label := Label.new()
	label.custom_minimum_size.x = 570
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func present(title: String, summary: String, listings: Array[String], hint: String) -> void:
	heading.text = title
	intro.text = summary
	for i in rows.size():
		rows[i].visible = i < listings.size()
		if rows[i].visible:
			rows[i].text = listings[i]
	footer.text = hint
