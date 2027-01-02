extends PanelContainer
## Sprint P3 · Shipwright Workbench UI modal (dark iron & burnished brass hardware plates).

signal recipe_chosen(recipe_id: String)
signal close_requested()

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")
const Workbench = preload("res://game/kit/workbench.gd")

var _stock_lbl: Label
var _status_lbl: Label
var _buttons: Dictionary = {}
var _plate_ok: StyleBoxFlat
var _plate_off: StyleBoxFlat
var _plate_hover: StyleBoxFlat

func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -390
	offset_right = 390
	offset_top = -245
	offset_bottom = 245
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 18, 14, true))

	_plate_ok = UiCraft.make_plate_style(Color("#25453d", 0.96), Palette.VERDIGRIS, 10, 6, true, false)
	_plate_off = UiCraft.make_plate_style(Color(Palette.IRON_PANEL, 0.94), Palette.BRASS_DIM, 10, 6, false, false)
	_plate_hover = UiCraft.make_plate_style(Color(Palette.WALNUT, 0.99), Palette.BRASS_BRIGHT, 10, 6, false, false)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "SHIPWRIGHT WORKBENCH · CRAFT & REPAIR"
	title.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	title.add_theme_font_size_override("font_size", 15)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	var close_b := Button.new()
	close_b.text = "F / Esc · Close"
	close_b.focus_mode = Control.FOCUS_NONE
	close_b.add_theme_font_size_override("font_size", 11)
	close_b.add_theme_color_override("font_color", Palette.PARCHMENT)
	close_b.add_theme_stylebox_override("normal", _plate_off)
	close_b.add_theme_stylebox_override("hover", _plate_hover)
	close_b.pressed.connect(func() -> void: close_requested.emit())
	head.add_child(close_b)

	_stock_lbl = Label.new()
	_stock_lbl.add_theme_color_override("font_color", Color("#b8e6d2"))
	_stock_lbl.add_theme_font_size_override("font_size", 12)
	col.add_child(_stock_lbl)

	var ind_hint := Label.new()
	ind_hint.text = "Powered Upgrades [B -> Tab]: Sawmill adds free Coal Coke & 4 Hemp Fibre · Ropeworks 3.3× Rope · Machine Workshop 2× Fittings + Gears/Shafts"
	ind_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ind_hint.add_theme_color_override("font_color", Palette.SAND_GOLD)
	ind_hint.add_theme_font_size_override("font_size", 10)
	col.add_child(ind_hint)

	for i in Workbench.RECIPES.size():
		var rec: Dictionary = Workbench.RECIPES[i]
		var rid := str(rec["id"])
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.add_theme_font_size_override("font_size", 12)
		btn.add_theme_color_override("font_color", Palette.PARCHMENT)
		btn.add_theme_color_override("font_hover_color", Palette.BRASS_BRIGHT)
		btn.add_theme_stylebox_override("normal", _plate_ok)
		btn.add_theme_stylebox_override("hover", _plate_hover)
		btn.pressed.connect(func() -> void: recipe_chosen.emit(rid))
		col.add_child(btn)
		_buttons[rid] = btn

	_status_lbl = Label.new()
	_status_lbl.text = "Press [1-6] or click a recipe to craft, repair T1, or smelt Volcanic Ore."
	_status_lbl.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	_status_lbl.add_theme_font_size_override("font_size", 11)
	col.add_child(_status_lbl)

	hide()

func set_status(msg: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg

func sync_from(bay_save) -> void:
	if bay_save == null:
		return
	var r: Dictionary = bay_save.resources
	_stock_lbl.text = "Dw:%d  Sc:%d  Br:%d  Pl:%d  Rp:%d  Ft:%d  Silk:%d  Ore:%d  Spools:%d" % [
		int(r.get("driftwood", 0)), int(r.get("scrap", 0)), int(r.get("brass", 0)),
		int(r.get("planks", 0)), int(r.get("rope", 0)), int(r.get("fittings", 0)),
		int(r.get("caldera_silk", 0)), int(r.get("volcanic_ore", 0)), int(bay_save.cable_spools),
	]
	for i in Workbench.RECIPES.size():
		var rec: Dictionary = Workbench.RECIPES[i]
		var rid := str(rec["id"])
		var btn: Button = _buttons[rid]
		var in_parts: Array[String] = []
		for k in rec["inputs"]:
			in_parts.append("%d %s" % [int(rec["inputs"][k]), str(k).capitalize()])
		var chk: Dictionary = Workbench.can_craft(rid, bay_save)
		var ok: bool = bool(chk["ok"])
		btn.text = "[%d]  %s   —   Cost: %s" % [i + 1, str(rec["name"]), ", ".join(in_parts)]
		btn.tooltip_text = str(rec["summary"]) if ok else str(chk.get("reason", ""))
		btn.add_theme_stylebox_override("normal", _plate_ok if ok else _plate_off)
		btn.add_theme_color_override("font_color", Color("#b8f5dc") if ok else Palette.PARCHMENT_DIM)
	if _status_lbl != null and _status_lbl.text.begins_with("Press [1-6]") and int(r.get("brass", 0)) == 0:
		_status_lbl.text = "Tip: Need Brass for Fittings [3]? Deposit Copper Beach/Lookout Crates here [F] or grapple offshore Brass Wreck Pods in Skiff/Plane [F]."
