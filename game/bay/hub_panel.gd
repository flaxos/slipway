extends PanelContainer
## Sprint P7 · Dark-iron & burnished brass Neighbour Hub Dockside Board.
## Handles Regional Cargo Loads, High-Margin Inter-Port Commerce, Specialist Recruits & Blueprints.

signal action_chosen(action_kind: String)
signal close_requested()

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")

var _title_lbl: Label
var _sub_lbl: Label
var _status_lbl: Label
var _btns: Dictionary = {}
var _plate_ok: StyleBoxFlat
var _plate_off: StyleBoxFlat
var _plate_hover: StyleBoxFlat

func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -385
	offset_right = 385
	offset_top = -195
	offset_bottom = 195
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
	_title_lbl = Label.new()
	_title_lbl.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	_title_lbl.add_theme_font_size_override("font_size", 15)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title_lbl)

	var close_b := Button.new()
	close_b.text = "F / Esc · Depart"
	close_b.focus_mode = Control.FOCUS_NONE
	close_b.add_theme_font_size_override("font_size", 11)
	close_b.add_theme_color_override("font_color", Palette.PARCHMENT)
	close_b.add_theme_stylebox_override("normal", _plate_off)
	close_b.add_theme_stylebox_override("hover", _plate_hover)
	close_b.pressed.connect(func() -> void: close_requested.emit())
	head.add_child(close_b)

	_sub_lbl = Label.new()
	_sub_lbl.add_theme_color_override("font_color", Color("#b8e6d2"))
	_sub_lbl.add_theme_font_size_override("font_size", 12)
	col.add_child(_sub_lbl)

	for aid in ["specialty", "trade", "blueprint", "recruit"]:
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 12)
		btn.add_theme_color_override("font_color", Palette.PARCHMENT)
		btn.add_theme_color_override("font_hover_color", Palette.BRASS_BRIGHT)
		btn.add_theme_stylebox_override("normal", _plate_ok)
		btn.add_theme_stylebox_override("hover", _plate_hover)
		btn.pressed.connect(func() -> void: action_chosen.emit(aid))
		col.add_child(btn)
		_btns[aid] = btn

	_status_lbl = Label.new()
	_status_lbl.text = "Press [1-4] for Regional Load, Commerce, Blueprint, or Crew Recruit."
	_status_lbl.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	_status_lbl.add_theme_font_size_override("font_size", 11)
	col.add_child(_status_lbl)
	hide()

func set_status(msg: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg

func sync_from(hub: Dictionary, save, berths: int, clock := -1.0, vehicle := "") -> void:
	if hub.is_empty() or save == null:
		return
	var hid: String = str(hub["id"])
	var is_boom: bool = (clock >= 0.0 and hid == NeighbourHubs.boom_hub_id(clock))
	var boom_left: int = ceili(NeighbourHubs.boom_time_left(maxf(0.0, clock)))
	var boom_tag := "  ·  ★ PORT BOOM +35%% (%ds)" % boom_left if is_boom else ""
	_title_lbl.text = "%s  ·  %s%s" % [str(hub["name"]).to_upper(), str(hub["subtitle"]), boom_tag]
	var r: Dictionary = save.resources
	var active_boom: Dictionary = NeighbourHubs.boom_hub(maxf(0.0, clock))
	var boom_note := "  ·  Boom: %s (+35%%)" % str(active_boom["name"]) if clock >= 0.0 else ""
	_sub_lbl.text = "Scrip: %d  ·  Crew: %d/%d  ·  Silk: %d  ·  Ore: %d  ·  Brass: %d%s" % [
		save.scrip, save.residents.size(), berths,
		int(r.get("caldera_silk", 0)), int(r.get("volcanic_ore", 0)), int(r.get("brass", 0)),
		boom_note,
	]
	var sp: Dictionary = hub["specialty"]
	var tr: Dictionary = hub["trade"]
	var bp: Dictionary = hub["blueprint"]
	var rc: Dictionary = hub["recruit"]
	var cargo := NeighbourHubs.cargo_label(save.regional_loads.get(vehicle, ""))
	(_btns["specialty"] as Button).text = "[1] %s" % (str(sp["label"]) if cargo.is_empty() else "Aboard · %s · Unload at First Light Wharf" % cargo)
	var base_scrip: int = int(tr["scrip"])
	var live_scrip: int = roundi(float(base_scrip) * NeighbourHubs.BOOM_BONUS_MULT) if is_boom else base_scrip
	var tr_lbl: String = str(tr["label"])
	if is_boom:
		tr_lbl = "%s -> +%d scrip [★ PORT BOOM +35%%]" % [tr_lbl.get_slice("(", 0).strip_edges(), live_scrip]
	(_btns["trade"] as Button).text = "[2] %s" % tr_lbl
	var bp_owned: bool = true
	for uid in bp["unlocks"]:
		if not str(uid) in save.unlocked_blueprints:
			bp_owned = false
	(_btns["blueprint"] as Button).text = "[3] %s — %s" % [str(bp["label"]), "OWNED ✓" if bp_owned else "%d scrip" % int(bp["cost_scrip"])]
	var rec_owned := false
	for res in save.residents:
		if str(res.get("id", "")) == str(rc["id"]):
			rec_owned = true
	(_btns["recruit"] as Button).text = "[4] Recruit %s (%s) — %s" % [str(rc["name"]), str(rc["role"]), "HIRED ✓" if rec_owned else "%d scrip" % int(rc["cost_scrip"])]
