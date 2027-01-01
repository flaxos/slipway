extends PanelContainer
## Sprint 01 + Sprint MP-4 · Anywhere 3-Column Cargo & Spatial Custody Ledger (`[L]`).
## Inspects all three physical custody pools anywhere in the archipelago:
##   1) First Light Home Warehouse (`save.resources`, `fish_baskets`, `fuel_drums`, `cable_spools`)
##   2) Local Remote / Frontier / Lanternmouth Staging Rack (`BayEngineering.rack_items`)
##   3) Vessel Holds (`Seaplane`, `Harbour Skiff`, and aero-grappled `Slung Wreck Pods`)
## Preserves 100% physical spatial custody: transfers only execute when docked/standing at
## First Light Loading Edge OR at an active Remote/Frontier Staging Site berth!

signal action_chosen(action_id: String)
signal close_requested()

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")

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
var _context_lbl: Label
var _col_home_lbl: Label
var _col_rack_lbl: Label
var _col_holds_lbl: Label
var _manifest_lbl: Label
var _storage_lbl: Label
var _status_lbl: Label
var _swap_veh_btn: Button
var _btns: Dictionary = {}
var _plate_ok: StyleBoxFlat
var _plate_off: StyleBoxFlat
var _plate_hover: StyleBoxFlat

func _ready() -> void:
	name = "CargoLoadPanel"
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -470
	offset_right = 470
	offset_top = -312
	offset_bottom = 322
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 16, 12, true))

	_plate_ok = UiCraft.make_plate_style(Color("#25453d", 0.96), Palette.VERDIGRIS, 8, 4, true, false)
	_plate_off = UiCraft.make_plate_style(Color(Palette.IRON_PANEL, 0.94), Palette.BRASS_DIM, 8, 4, false, false)
	_plate_hover = UiCraft.make_plate_style(Color(Palette.WALNUT, 0.99), Palette.BRASS_BRIGHT, 8, 4, false, false)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)
	_title_lbl = Label.new()
	_title_lbl.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	_title_lbl.add_theme_font_size_override("font_size", 14)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title_lbl)

	_swap_veh_btn = Button.new()
	_swap_veh_btn.text = "[Tab] Switch Hold"
	_swap_veh_btn.focus_mode = Control.FOCUS_NONE
	_swap_veh_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_swap_veh_btn.add_theme_font_size_override("font_size", 11)
	_swap_veh_btn.add_theme_color_override("font_color", Palette.PARCHMENT)
	_swap_veh_btn.add_theme_stylebox_override("normal", _plate_off)
	_swap_veh_btn.add_theme_stylebox_override("hover", _plate_hover)
	_swap_veh_btn.pressed.connect(func() -> void: action_chosen.emit("swap_vehicle"))
	head.add_child(_swap_veh_btn)

	var close_b := Button.new()
	close_b.text = "L / Esc · Close"
	close_b.focus_mode = Control.FOCUS_NONE
	close_b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_b.add_theme_font_size_override("font_size", 11)
	close_b.add_theme_color_override("font_color", Palette.PARCHMENT)
	close_b.add_theme_stylebox_override("normal", _plate_off)
	close_b.add_theme_stylebox_override("hover", _plate_hover)
	close_b.pressed.connect(func() -> void: close_requested.emit())
	head.add_child(close_b)

	_context_lbl = Label.new()
	_context_lbl.add_theme_color_override("font_color", Palette.AMBER_GLOW)
	_context_lbl.add_theme_font_size_override("font_size", 11)
	col.add_child(_context_lbl)

	# 3-Column Spatial Custody Ledger Summary Cards
	var cols_row := HBoxContainer.new()
	cols_row.add_theme_constant_override("separation", 8)
	col.add_child(cols_row)
	_col_home_lbl = _make_custody_column(cols_row, "1 · FIRST LIGHT WAREHOUSE", Color("#b8e6d2"))
	_col_rack_lbl = _make_custody_column(cols_row, "2 · LOCAL STAGING RACK", Color("#9fd8ea"))
	_col_holds_lbl = _make_custody_column(cols_row, "3 · VESSEL HOLDS & PODS", Color("#ffd88a"))

	_manifest_lbl = Label.new()
	_manifest_lbl.add_theme_color_override("font_color", Color("#ffd88a"))
	_manifest_lbl.add_theme_font_size_override("font_size", 11)
	col.add_child(_manifest_lbl)

	_storage_lbl = Label.new()
	_storage_lbl.visible = false
	col.add_child(_storage_lbl)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 4)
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

	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 8)
	col.add_child(bot_row)
	var jb := _make_btn("preset:jacks")
	jb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_row.add_child(jb)
	var ub := _make_btn("unload_all")
	ub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_row.add_child(ub)

	_status_lbl = Label.new()
	_status_lbl.text = "Goods loaded aboard leave shore stock immediately — zero remote inventory teleportation."
	_status_lbl.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	_status_lbl.add_theme_font_size_override("font_size", 11)
	col.add_child(_status_lbl)
	hide()

func _make_custody_column(parent: Control, hdr_txt: String, body_col: Color) -> Label:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", UiCraft.make_recessed_style(8, 5, Palette.BRASS_DIM))
	parent.add_child(frame)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	frame.add_child(vb)
	var h := Label.new()
	h.text = hdr_txt
	h.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	h.add_theme_font_size_override("font_size", 10)
	vb.add_child(h)
	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_color_override("font_color", body_col)
	body.add_theme_font_size_override("font_size", 10)
	vb.add_child(body)
	return body

func _make_btn(action_id: String) -> Button:
	var btn := Button.new()
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.add_theme_font_size_override("font_size", 11)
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

static func _compact_stock_str(items: Dictionary, include_zero := false) -> String:
	var abbr := [
		["driftwood", "Dw"], ["scrap", "Sc"], ["brass", "Br"], ["planks", "Pl"],
		["rope", "Rp"], ["fittings", "Ft"], ["caldera_silk", "Silk"], ["volcanic_ore", "Ore"],
		["coal_coke", "Coke"], ["hemp_fibre", "Hemp"], ["ingot_metal", "Ing"],
		["gears", "Gr"], ["shafts", "Sh"], ["reinforced_cable", "RCbl"],
	]
	var parts: Array[String] = []
	for pair in abbr:
		var q := int(items.get(pair[0], 0))
		if q > 0 or include_zero:
			parts.append("%s %d" % [pair[1], q])
	return " · ".join(parts) if not parts.is_empty() else "Empty"

func sync_from(save, vehicle: String, craft_name: String, storage_cap: int, transfer_mode := "first_light", local_site_id := "", slung_count := 0) -> void:
	if save == null:
		return
	var vname := NeighbourHubs.vehicle_label(vehicle, craft_name)
	var units := NeighbourHubs.vehicle_cargo_count(save, vehicle)
	var manifest := NeighbourHubs.vehicle_manifest_label(save, vehicle)
	var mark := NeighbourHubs.vehicle_mark(save, vehicle)
	var at_fl := (transfer_mode == "first_light")
	var at_remote := (transfer_mode == "remote_rack" and not local_site_id.is_empty())
	var site_spec := BayEngineering.site_by_id(local_site_id) if not local_site_id.is_empty() else {}
	var site_name := str(site_spec.get("name", local_site_id)) if not site_spec.is_empty() else "No Nearby Remote Staging Site"
	var site_short := str(site_spec.get("short", "RACK")) if not site_spec.is_empty() else "RACK"

	_title_lbl.text = "CARGO & CUSTODY LEDGER [L]  ·  ACTIVE HOLD: %s (%d/%d)" % [vname.to_upper(), units, NeighbourHubs.VEHICLE_CARGO_CAP]
	if at_fl:
		_context_lbl.text = "DOCKED AT FIRST LIGHT LOADING EDGE — Pack / Unpack directly between Home Warehouse & %s." % vname
		_context_lbl.add_theme_color_override("font_color", Color("#7ef0c8"))
	elif at_remote:
		_context_lbl.text = "DOCKED AT %s — Load / Unload directly between Local Staging Rack & %s." % [site_name.to_upper(), vname]
		_context_lbl.add_theme_color_override("font_color", Color("#8adcf5"))
	else:
		_context_lbl.text = "IN TRANSIT / READ-ONLY AUDIT — Inspecting all 3 custody pools (moor at First Light Wharf or a Remote Staging Site to transfer)."
		_context_lbl.add_theme_color_override("font_color", Palette.AMBER_GLOW)

	# Column 1: First Light Home Warehouse
	var home_body := _compact_stock_str(save.resources)
	_col_home_lbl.text = "Cap %d · Spools %d · Fish %d · Fuel %d\n%s" % [
		storage_cap, int(save.cable_spools), int(save.fish_baskets), int(save.fuel_drums), home_body,
	]
	_storage_lbl.text = _col_home_lbl.text

	# Column 2: Local Remote / Frontier Staging Rack
	if local_site_id.is_empty():
		_col_rack_lbl.text = "None at current position.\nFly/sail to an Outpost, Claimed Frontier Hold, or Lanternmouth Basin."
	else:
		var r_items := BayEngineering.rack_items(save, local_site_id)
		var r_used := BayEngineering.rack_total_count(save, local_site_id)
		_col_rack_lbl.text = "%s (%d/%d crates)\n%s" % [site_name, r_used, BayEngineering.RACK_CAP, _compact_stock_str(r_items)]

	# Column 3: Both Vessel Holds + Slung Wreck Pods
	var cr_m := NeighbourHubs.vehicle_manifest_label(save, "craft")
	var sk_m := NeighbourHubs.vehicle_manifest_label(save, "skiff")
	_col_holds_lbl.text = "%s (%d/8): %s\nSkiff (%d/8): %s%s" % [
		craft_name, NeighbourHubs.vehicle_cargo_count(save, "craft"), ("Empty" if cr_m.is_empty() else cr_m),
		NeighbourHubs.vehicle_cargo_count(save, "skiff"), ("Empty" if sk_m.is_empty() else sk_m),
		(" · Slung Pods: %d/4" % slung_count) if slung_count > 0 else "",
	]

	if manifest.is_empty():
		_manifest_lbl.text = "Selected Hold (%s): EMPTY — use [Tab] to inspect/load the other vessel." % vname
	else:
		_manifest_lbl.text = "Selected Hold (%s [%s]): %s" % [vname, mark if not mark.is_empty() else "SEALED PARCEL", manifest]

	var room := NeighbourHubs.VEHICLE_CARGO_CAP - units
	var inbound_hid: String = save.vehicle_inbound_hub(vehicle)
	var rack_map := BayEngineering.rack_items(save, local_site_id) if not local_site_id.is_empty() else {}
	var rack_room := (BayEngineering.RACK_CAP - BayEngineering.rack_total_count(save, local_site_id)) if not local_site_id.is_empty() else 0

	for spec in PACK_ITEMS:
		var rid := str(spec["id"])
		var btn: Button = _btns["pack:%s" % rid]
		var ubtn: Button = _btns["unpack:%s" % rid]
		var home_n := int(save.fish_baskets) if rid == "fish_baskets" else (int(save.fuel_drums) if rid == "fuel_drums" else int(save.resources.get(rid, 0)))
		var rack_n := int(rack_map.get(rid, 0))
		var aboard_n := int(save.vehicle_items(vehicle).get(rid, 0))
		var can_pack := false
		var can_unpack := false
		if at_fl:
			can_pack = home_n > 0 and inbound_hid.is_empty() and room > 0
			can_unpack = aboard_n > 0
			btn.text = "[%s] +1 %s  (Home %d · Hold %d)" % [str(spec["key"]), str(spec["label"]), home_n, aboard_n]
		elif at_remote:
			var rack_type_ok := not (rid in ["fish_baskets", "fuel_drums"])
			can_pack = rack_type_ok and rack_n > 0 and room > 0
			can_unpack = rack_type_ok and aboard_n > 0 and rack_room > 0
			btn.text = "[%s] +1 %s  (%s %d · Hold %d)" % [str(spec["key"]), str(spec["label"]), site_short, rack_n, aboard_n]
		else:
			btn.text = "[%s] %s  (Home %d · Hold %d)" % [str(spec["key"]), str(spec["label"]), home_n, aboard_n]
		btn.add_theme_stylebox_override("normal", _plate_ok if can_pack else _plate_off)
		ubtn.add_theme_stylebox_override("normal", _plate_ok if can_unpack else _plate_off)

	var jack_ok := at_fl and inbound_hid.is_empty() and int(save.resources.get("fittings", 0)) >= 1 and int(save.resources.get("rope", 0)) >= 1 and room >= 2
	var jb: Button = _btns["preset:jacks"]
	jb.text = "[9] Seal Barnacle Jack Parcel (+1 Fit + 1 Rope -> %s)" % vname
	jb.add_theme_stylebox_override("normal", _plate_ok if jack_ok else _plate_off)

	var ub: Button = _btns["unload_all"]
	if at_remote:
		ub.text = "[0] Unload Hold -> %s Staging Rack (%s)" % [site_short, "Empty" if manifest.is_empty() else manifest]
		ub.add_theme_stylebox_override("normal", _plate_ok if (not manifest.is_empty() and rack_room > 0) else _plate_off)
	else:
		ub.text = "[0] Return Hold -> First Light Wharf (%s)" % ("Empty" if manifest.is_empty() else manifest)
		ub.add_theme_stylebox_override("normal", _plate_ok if (at_fl and not manifest.is_empty()) else _plate_off)
