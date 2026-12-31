extends PanelContainer
## Sprint D4 · Compact Riveted-Brass In-Game World & Town Authoring Studio Drawer (F9).
## 3 tabs: Kit Pieces (21), Terrain Stamps (5 landforms w/ scale), and Prefab Library (Stamp & Save v2 JSON).

signal tab_changed(tab_id: String)
signal kit_selected(idx: int)
signal stamp_kind_selected(kind: String)
signal scale_adjusted(dw: float, dh: float)
signal action_requested(action_id: String, payload: String)
signal close_requested()

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const TerrainStampManager = preload("res://game/terrain/terrain_stamp_manager.gd")

var active_tab := "kit"  ## "kit" | "stamps" | "prefabs"
var _tab_btns: Dictionary = {}
var _body: VBoxContainer
var _status_lbl: Label
var _cam_lbl: Label
var _plate_on: StyleBoxFlat
var _plate_off: StyleBoxFlat
var _plate_hover: StyleBoxFlat
var _prefab_entries: Array[Dictionary] = []

func _ready() -> void:
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_left = -350
	offset_right = -14
	offset_top = 14
	offset_bottom = 528
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 12, 10, true))

	_plate_on = UiCraft.make_plate_style(Color("#25453d", 0.96), Palette.VERDIGRIS, 7, 4, true, false)
	_plate_off = UiCraft.make_plate_style(Color(Palette.IRON_PANEL, 0.94), Palette.BRASS_DIM, 7, 4, false, false)
	_plate_hover = UiCraft.make_plate_style(Color(Palette.WALNUT, 0.99), Palette.BRASS_BRIGHT, 7, 4, false, false)

	var root_col := VBoxContainer.new()
	root_col.add_theme_constant_override("separation", 6)
	add_child(root_col)

	var hdr := HBoxContainer.new()
	root_col.add_child(hdr)
	var title := Label.new()
	title.text = "WORLD & TOWN STUDIO · F9"
	title.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	title.add_theme_font_size_override("font_size", 13)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	var close_b := _make_btn("F9 · Exit", false, 11)
	close_b.pressed.connect(func() -> void: close_requested.emit())
	hdr.add_child(close_b)

	_cam_lbl = Label.new()
	_cam_lbl.text = "Free-Fly: WASD · Space/C Elev · RMB/Arrows Look · MMB Pan · Wheel Dolly · Q/E Rot · F/Click Place"
	_cam_lbl.add_theme_color_override("font_color", Color("#b8e6d2"))
	_cam_lbl.add_theme_font_size_override("font_size", 10)
	_cam_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root_col.add_child(_cam_lbl)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	root_col.add_child(tabs)
	for td in [["kit", "Kit (21)"], ["stamps", "Landforms (5)"], ["prefabs", "Prefabs"]]:
		var tid := str(td[0])
		var b := _make_btn(str(td[1]), tid == active_tab, 11)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void: select_tab(tid))
		tabs.add_child(b)
		_tab_btns[tid] = b

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_col.add_child(scroll)

	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 4)
	scroll.add_child(_body)

	_status_lbl = Label.new()
	_status_lbl.text = "Author Studio ready — unlimited placement, terrain stamps & v2 JSON prefabs."
	_status_lbl.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	_status_lbl.add_theme_font_size_override("font_size", 10)
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root_col.add_child(_status_lbl)

	hide()

func _make_btn(txt: String, active := false, fsize := 11) -> Button:
	var b := Button.new()
	b.text = txt
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", fsize)
	b.add_theme_color_override("font_color", Palette.PARCHMENT)
	b.add_theme_color_override("font_hover_color", Palette.BRASS_BRIGHT)
	b.add_theme_stylebox_override("normal", _plate_on if active else _plate_off)
	b.add_theme_stylebox_override("hover", _plate_hover)
	return b

func select_tab(tid: String) -> void:
	active_tab = tid
	for k in _tab_btns:
		(_tab_btns[k] as Button).add_theme_stylebox_override("normal", _plate_on if k == active_tab else _plate_off)
	tab_changed.emit(active_tab)

func set_status(msg: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg

func sync_studio(kit_idx: int, stamp_kind: String, scale_w: float, scale_h: float, cam_pos: Vector3, stamp_count: int, piece_count: int, prefabs: Array[Dictionary]) -> void:
	_prefab_entries = prefabs
	if _cam_lbl != null:
		_cam_lbl.text = "Cam (%.0f, %.0f, %.0f) · Stamps: %d · Pieces: %d\nWASD Fly · Space/C Elev · RMB/Arrows Look · MMB Pan · Wheel Dolly · Q/E Rot · [/] Scale · F/Click Place" % [
			cam_pos.x, cam_pos.y, cam_pos.z, stamp_count, piece_count]
	if _body == null:
		return
	for c in _body.get_children():
		c.queue_free()

	if active_tab == "kit":
		var pieces := KitCatalog.all_pieces()
		for i in pieces.size():
			var kp: Resource = pieces[i]
			var b := _make_btn("%02d · %s" % [i + 1, str(kp.display_name)], i == kit_idx, 11)
			var cap_i := i
			b.pressed.connect(func() -> void: kit_selected.emit(cap_i))
			_body.add_child(b)
	elif active_tab == "stamps":
		var info := Label.new()
		info.text = "Scale Width: %.2fx  ·  Height: %.2fx  ([ / ] keys)" % [scale_w, scale_h]
		info.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
		info.add_theme_font_size_override("font_size", 11)
		_body.add_child(info)
		var srow := HBoxContainer.new()
		srow.add_theme_constant_override("separation", 4)
		_body.add_child(srow)
		for sd in [["W-", -0.2, 0.0], ["W+", 0.2, 0.0], ["H-", 0.0, -0.2], ["H+", 0.0, 0.2]]:
			var sb := _make_btn(str(sd[0]), false, 11)
			sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var dw: float = float(sd[1])
			var dh: float = float(sd[2])
			sb.pressed.connect(func() -> void: scale_adjusted.emit(dw, dh))
			srow.add_child(sb)
		for sk in TerrainStampManager.STAMP_KINDS:
			var lbl := str(TerrainStampManager.STAMP_META[sk]["label"])
			var b := _make_btn("Landform · %s" % lbl, sk == stamp_kind, 11)
			var cap_k := str(sk)
			b.pressed.connect(func() -> void: stamp_kind_selected.emit(cap_k))
			_body.add_child(b)
		var place_b := _make_btn("★ Stamp Landform At Cursor [F]", true, 11)
		place_b.pressed.connect(func() -> void: action_requested.emit("place_stamp", stamp_kind))
		_body.add_child(place_b)
		var rem_b := _make_btn("✕ Remove Nearest Terrain Stamp [X]", false, 11)
		rem_b.pressed.connect(func() -> void: action_requested.emit("remove_stamp", ""))
		_body.add_child(rem_b)
	else:
		var save_b := _make_btn("★ Save Current Bay -> JSON v2 Prefab", true, 11)
		save_b.pressed.connect(func() -> void: action_requested.emit("save_prefab", "studio_bay_custom"))
		_body.add_child(save_b)
		var hdr := Label.new()
		hdr.text = "PREFAB LIBRARY (Click to Stamp at Cursor):"
		hdr.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
		hdr.add_theme_font_size_override("font_size", 11)
		_body.add_child(hdr)
		for pf in _prefab_entries:
			var b := _make_btn("Stamp · %s (%s)" % [str(pf["name"]), str(pf["source"])], false, 11)
			var ppath := str(pf["path"])
			b.pressed.connect(func() -> void: action_requested.emit("stamp_prefab", ppath))
			_body.add_child(b)
