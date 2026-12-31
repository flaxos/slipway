extends PanelContainer
## Burnished Brass Aerial Rigging Blueprint Panel (toggled with `I`).
## Lets the player pan a 3D build cursor, place modular pontoons/pylons/pulleys/lifts/balloons/sky-docks,
## snap cables between anchors, or collect earnings from their operating contraption network.

signal module_selected(kind: String)
signal action_pressed(action: String)

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")
const Rigging = preload("res://game/rigging.gd")

var title_label: Label
var stats_label: Label
var objective_label: Label
var ground_label: Label
var status_label: Label
var mod_buttons: Dictionary = {}
var place_btn: Button
var link_btn: Button
var collect_btn: Button
var spool_btn: Button

var _btn_normal: StyleBoxFlat
var _btn_selected: StyleBoxFlat
var _btn_hover: StyleBoxFlat

const SHORT_NAMES := {
	"pontoon": "Pontoon",
	"pylon": "Winch",
	"pulley": "Pulley",
	"lift": "Cliff-Lift",
	"balloon": "Balloon",
	"dock_ring": "Sky-Dock",
	"turret": "Flak",
	"beacon_mast": "Beacon",
	"windmill": "Windmill",
	"drydock": "Drydock",
}

func _ready() -> void:
	position = Vector2(20, 198)
	custom_minimum_size = Vector2(468, 0)
	add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 14, 10, true))

	_btn_normal = UiCraft.make_plate_style(Color(Palette.IRON_PANEL, 0.94), Palette.BRASS_DIM, 8, 2, false, false)
	_btn_selected = UiCraft.make_plate_style(Color(Palette.WALNUT, 0.98), Palette.BRASS_BRIGHT, 8, 2, true, false)
	_btn_hover = UiCraft.make_plate_style(Color(Palette.IRON_HOVER, 0.98), Palette.BRASS, 8, 2, false, false)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	title_label = _lbl(head, "AERIAL RIGGING & PULLEYS", 14, Palette.BRASS_BRIGHT)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close_b := _btn("I / Esc", "close")
	head.add_child(close_b)

	stats_label = _lbl(col, "0 nodes · 0 cables · 0 scrip/cycle", 11, Palette.VERDIGRIS)
	objective_label = _lbl(col, "", 11, Palette.AMBER_GLOW)
	ground_label = _lbl(col, "", 11, Color("#6dffb0"))
	status_label = _lbl(col, "WASD/↑↓ Pan Cursor · Enter Place · L Link Nearest · N Fly Cable", 11, Palette.PARCHMENT_DIM)
	col.add_child(HSeparator.new())

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 4)
	col.add_child(grid)

	for idx in Rigging.MODULES.size():
		var m: Dictionary = Rigging.MODULES[idx]
		var kind := str(m["kind"])
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.text = "%d %s (%d)" % [idx + 1, str(SHORT_NAMES.get(kind, m["name"])), int(m["cost"])]
		b.add_theme_font_size_override("font_size", 11)
		b.add_theme_color_override("font_color", Palette.PARCHMENT)
		b.add_theme_color_override("font_hover_color", Palette.BRASS_BRIGHT)
		b.pressed.connect(func() -> void: module_selected.emit(kind))
		grid.add_child(b)
		mod_buttons[kind] = b

	col.add_child(HSeparator.new())
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	col.add_child(act_row)
	place_btn = _btn("Enter · Place", "place")
	place_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_row.add_child(place_btn)
	link_btn = _btn("L · Link Nearest", "link")
	link_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_row.add_child(link_btn)
	collect_btn = _btn("C · Collect +0", "collect")
	collect_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_row.add_child(collect_btn)
	spool_btn = _btn("B · Load Spool", "spool")
	spool_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(spool_btn)
	hide()

func _style(bg: Color, bd: Color, w: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bd
	s.set_border_width_all(w)
	s.set_corner_radius_all(2)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	return s

func _lbl(parent: Control, txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l

func _btn(txt: String, act: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	b.add_theme_stylebox_override("normal", _btn_normal)
	b.add_theme_stylebox_override("hover", _btn_hover)
	b.add_theme_stylebox_override("pressed", _btn_selected)
	b.pressed.connect(func() -> void: action_pressed.emit(act))
	return b

func sync_rigging(rig: Rigging, selected_kind: String, available_scrip: int, cursor_pos: Vector3, ground: Dictionary = {}, spools := 0, spool_cap := 4, objective := "", yard_name := "", drydock_unlocked := false) -> void:
	stats_label.text = "%d Anchors · %d Cables · Cable %d/%d spools · +%d scrip/35s · Purse %d" % [
		rig.nodes.size(), rig.links.size(), spools, spool_cap, rig.cycle_payout(), rig.pending_scrip
	]
	objective_label.text = objective
	objective_label.visible = not objective.is_empty()
	if ground.is_empty():
		ground_label.visible = false
	else:
		ground_label.visible = true
		if bool(ground.get("ok", false)):
			var p: Vector3 = ground.get("pos", cursor_pos)
			ground_label.text = "✔ Seats on %s at %.0f m" % [str(ground.get("surface", "ground")), p.y]
			ground_label.add_theme_color_override("font_color", Color("#6dffb0"))
		else:
			ground_label.text = "✖ " + str(ground.get("reason", "Can't anchor here."))
			ground_label.add_theme_color_override("font_color", Color("#ff8a70"))
	var spec := Rigging.module_spec(selected_kind)
	var spring_tag := "  [HOT SPRING THERMAL!]" if rig.is_over_hot_spring(cursor_pos) else ""
	status_label.text = "%s%s" % [str(spec.get("summary", "")), spring_tag]
	spool_btn.text = ("B · Load Spool (%s)" % yard_name) if not yard_name.is_empty() else "B · Spools at a yard"
	spool_btn.disabled = yard_name.is_empty() or spools >= spool_cap
	for kind in mod_buttons:
		var b: Button = mod_buttons[kind]
		if kind == "drydock":
			b.text = "0 Drydock (150)" if drydock_unlocked else "0 Drydock [Arch]"
			b.disabled = not drydock_unlocked
		var st := _btn_selected if kind == selected_kind else _btn_normal
		b.add_theme_stylebox_override("normal", st)
		b.add_theme_stylebox_override("hover", _btn_selected if kind == selected_kind else _btn_hover)
		b.add_theme_stylebox_override("pressed", _btn_selected)
	var cost := int(spec.get("cost", 0))
	place_btn.text = "Enter · Build (-%d)" % cost
	place_btn.disabled = available_scrip < cost or (selected_kind == "drydock" and not drydock_unlocked)
	collect_btn.text = "C · Collect +%d" % rig.pending_scrip
	collect_btn.disabled = rig.pending_scrip <= 0
