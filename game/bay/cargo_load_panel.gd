extends PanelContainer
## Living Archipelago Sprint 01 · First Light Pier Cargo Loading Manifest.
## Lets the player physically pack goods from First Light's wharf stockpile into
## their moored Harbour Skiff or Seaplane before departing, and return outbound or
## inbound parcels cleanly back into home storage (with full-store protection).

signal action_chosen(action_id: String)
signal close_requested()

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")

const PACK_ITEMS := [
	{"id": "driftwood", "key": "1", "label": "Driftwood"},
	{"id": "scrap", "key": "2", "label": "Scrap"},
	{"id": "brass", "key": "3", "label": "Brass"},
	{"id": "planks", "key": "4", "label": "Planks"},
	{"id": "rope", "key": "5", "label": "Rope"},
	{"id": "fittings", "key": "6", "label": "Brass Fittings"},
	{"id": "caldera_silk", "key": "7", "label": "Caldera Silk"},
	{"id": "volcanic_ore", "key": "8", "label": "Volcanic Ore"},
	{"id": "fish_baskets", "key": "B", "label": "Fish Baskets"},
	{"id": "fuel_drums", "key": "D", "label": "Fuel Drums"},
	{"id": "coal_coke", "key": "C", "label": "Coal Coke"},
	{"id": "hemp_fibre", "key": "H", "label": "Hemp Fibre"},
	{"id": "ingot_metal", "key": "I", "label": "Metal Ingots"},
	{"id": "gears", "key": "G", "label": "Machined Gears"},
	{"id": "shafts", "key": "S", "label": "Drive Shafts"},
	{"id": "reinforced_cable", "key": "R", "label": "Steel Cable"},
]

var _title_lbl: Label
var _manifest_lbl: Label
var _storage_lbl: Label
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
	offset_left = -410
	offset_right = 410
	offset_top = -295
	offset_bottom = 295
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 18, 14, true))

	_plate_ok = UiCraft.make_plate_style(Color("#25453d", 0.96), Palette.VERDIGRIS, 10, 5, true, false)
	_plate_off = UiCraft.make_plate_style(Color(Palette.IRON_PANEL, 0.94), Palette.BRASS_DIM, 10, 5, false, false)
	_plate_hover = UiCraft.make_plate_style(Color(Palette.WALNUT, 0.99), Palette.BRASS_BRIGHT, 10, 5, false, false)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7)
	add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	_title_lbl = Label.new()
	_title_lbl.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	_title_lbl.add_theme_font_size_override("font_size", 15)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title_lbl)

	var close_b := Button.new()
	close_b.text = "L / Esc · Close"
	close_b.focus_mode = Control.FOCUS_NONE
	close_b.add_theme_font_size_override("font_size", 11)
	close_b.add_theme_color_override("font_color", Palette.PARCHMENT)
	close_b.add_theme_stylebox_override("normal", _plate_off)
	close_b.add_theme_stylebox_override("hover", _plate_hover)
	close_b.pressed.connect(func() -> void: close_requested.emit())
	head.add_child(close_b)

	_manifest_lbl = Label.new()
	_manifest_lbl.add_theme_color_override("font_color", Color("#ffd88a"))
	_manifest_lbl.add_theme_font_size_override("font_size", 12)
	col.add_child(_manifest_lbl)

	_storage_lbl = Label.new()
	_storage_lbl.add_theme_color_override("font_color", Color("#b8e6d2"))
	_storage_lbl.add_theme_font_size_override("font_size", 11)
	col.add_child(_storage_lbl)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	col.add_child(grid)
	for spec in PACK_ITEMS:
		var rid := str(spec["id"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var btn := _make_btn("pack:%s" % rid)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(btn)
		var ubtn := _make_btn("unpack:%s" % rid)
		ubtn.text = "-1"
		ubtn.custom_minimum_size = Vector2(36, 0)
		ubtn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(ubtn)
		grid.add_child(row)

	for extra_id in ["preset:jacks", "unload_all"]:
		col.add_child(_make_btn(extra_id))

	_status_lbl = Label.new()
	_status_lbl.text = "Goods loaded aboard leave First Light building stock until unloaded back at the pier."
	_status_lbl.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	_status_lbl.add_theme_font_size_override("font_size", 11)
	col.add_child(_status_lbl)
	hide()

func _make_btn(action_id: String) -> Button:
	var btn := Button.new()
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_color_override("font_color", Palette.PARCHMENT)
	btn.add_theme_color_override("font_hover_color", Palette.BRASS_BRIGHT)
	btn.add_theme_stylebox_override("normal", _plate_ok)
	btn.add_theme_stylebox_override("hover", _plate_hover)
	btn.pressed.connect(func() -> void: action_chosen.emit(action_id))
	_btns[action_id] = btn
	return btn

func set_status(msg: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg

func sync_from(save, vehicle: String, craft_name: String, storage_cap: int) -> void:
	if save == null:
		return
	var vname := NeighbourHubs.vehicle_label(vehicle, craft_name)
	var units := NeighbourHubs.vehicle_cargo_count(save, vehicle)
	var manifest := NeighbourHubs.vehicle_manifest_label(save, vehicle)
	var mark := NeighbourHubs.vehicle_mark(save, vehicle)
	_title_lbl.text = "FIRST LIGHT LOADING EDGE  ·  %s (%d/%d UNITS)" % [vname.to_upper(), units, NeighbourHubs.VEHICLE_CARGO_CAP]
	if manifest.is_empty():
		_manifest_lbl.text = "Aboard %s: EMPTY — pack export or barter goods below before casting off." % vname
	else:
		_manifest_lbl.text = "Aboard %s [%s]: %s" % [vname, mark if not mark.is_empty() else "SEALED PARCEL", manifest]
	_storage_lbl.text = "Wharf Cap: %d  ·  Wood %d · Planks %d · Rope %d · Fittings %d · Silk %d · Ore %d · Fish %d" % [
		storage_cap,
		int(save.resources.get("driftwood", 0)),
		int(save.resources.get("planks", 0)),
		int(save.resources.get("rope", 0)),
		int(save.resources.get("fittings", 0)),
		int(save.resources.get("caldera_silk", 0)),
		int(save.resources.get("volcanic_ore", 0)),
		int(save.fish_baskets),
	]
	var room := NeighbourHubs.VEHICLE_CARGO_CAP - units
	var inbound_hid: String = save.vehicle_inbound_hub(vehicle)
	var can_pack_out := inbound_hid.is_empty() and room > 0
	for spec in PACK_ITEMS:
		var rid := str(spec["id"])
		var btn: Button = _btns["pack:%s" % rid]
		var ubtn: Button = _btns["unpack:%s" % rid]
		var have := int(save.fish_baskets) if rid == "fish_baskets" else (int(save.fuel_drums) if rid == "fuel_drums" else int(save.resources.get(rid, 0)))
		var aboard_n := int(save.vehicle_items(vehicle).get(rid, 0))
		var ok := have > 0 and can_pack_out
		btn.text = "[%s] +1 %s  (Home %d · Aboard %d)" % [str(spec["key"]), str(spec["label"]), have, aboard_n]
		btn.add_theme_stylebox_override("normal", _plate_ok if ok else _plate_off)
		ubtn.add_theme_stylebox_override("normal", _plate_ok if aboard_n > 0 else _plate_off)

	var jack_ok := can_pack_out and int(save.resources.get("fittings", 0)) >= 1 and int(save.resources.get("rope", 0)) >= 1 and room >= 2
	var jb: Button = _btns["preset:jacks"]
	jb.text = "[9] Seal Mixed Parcel for Barnacle Jack's (+1 Fitting + 1 Rope -> %s)" % vname
	jb.add_theme_stylebox_override("normal", _plate_ok if jack_ok else _plate_off)

	var ub: Button = _btns["unload_all"]
	ub.text = "[0] Return All Aboard Cargo to First Light Wharf (%s)" % ("Empty" if manifest.is_empty() else manifest)
	ub.add_theme_stylebox_override("normal", _plate_ok if not manifest.is_empty() else _plate_off)
