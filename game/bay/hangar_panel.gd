extends PanelContainer
## Sprint P8 · Dark-iron & burnished brass Fleet Hangar, Aircraft Commission & AI Pilot Dispatch Panel.

signal action_chosen(action_id: String)
signal close_requested()

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")
const BayFleet = preload("res://game/bay/bay_fleet.gd")

var _head_lbl: Label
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
	offset_left = -415
	offset_right = 415
	offset_top = -265
	offset_bottom = 265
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
	title.text = "SEAPLANE HANGAR SLIP · FLEET & AI SUPPLY PILOTS"
	title.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	title.add_theme_font_size_override("font_size", 15)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	var close_b := Button.new()
	close_b.text = "G / Esc · Close"
	close_b.focus_mode = Control.FOCUS_NONE
	close_b.add_theme_font_size_override("font_size", 11)
	close_b.add_theme_color_override("font_color", Palette.PARCHMENT)
	close_b.add_theme_stylebox_override("normal", _plate_off)
	close_b.add_theme_stylebox_override("hover", _plate_hover)
	close_b.pressed.connect(func() -> void: close_requested.emit())
	head.add_child(close_b)

	_head_lbl = Label.new()
	_head_lbl.add_theme_color_override("font_color", Color("#b8e6d2"))
	_head_lbl.add_theme_font_size_override("font_size", 12)
	col.add_child(_head_lbl)

	var ids := ["craft:albatross", "craft:moth", "craft:gannet", "craft:sovereign", "route:moth:wrens", "route:albatross:kiln", "route:gannet:kiln", "route:sovereign:wrens"]
	for aid in ids:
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
	_status_lbl.text = "Press [1-4] to Commission / Fly Seaplane, or [5-8] to Dispatch Specialized AI Supply Runs."
	_status_lbl.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	_status_lbl.add_theme_font_size_override("font_size", 11)
	col.add_child(_status_lbl)
	hide()

func set_status(msg: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg

func sync_from(save, fleet) -> void:
	if save == null:
		return
	var active_sp: Dictionary = BayFleet.spec_for(save.craft_id)
	var sling_cap: int = BayFleet.sling_cap_for(save.craft_id)
	var deliv_n: int = int(fleet.deliveries_total) if fleet != null else 0
	_head_lbl.text = "Active Slip: %s (%d Sling Pods)  ·  Fleet: %d/4  ·  AI Routes: %d (Deliveries: %d)  ·  Scrip: %d  ·  Crew: %d" % [
		str(active_sp["name"]), sling_cap, save.owned_craft.size(), save.supply_routes.size(), deliv_n, save.scrip, save.residents.size(),
	]
	var craft_order := ["albatross", "moth", "gannet", "sovereign"]
	for i in craft_order.size():
		var cid: String = str(craft_order[i])
		var sp: Dictionary = BayFleet.CRAFT_SPECS[cid]
		var owned: bool = (cid in save.owned_craft)
		var active: bool = (save.craft_id == cid)
		var tag := "ACTIVE SLIP ✓" if active else ("OWNED · Select [Fly]" if owned else "%d scrip · Buy & Fly" % int(sp["cost_scrip"]))
		(_btns["craft:" + cid] as Button).text = "[%d] %s (%s) — %s" % [i + 1, str(sp["name"]), str(sp["summary"]), tag]
	var active_routes := {}
	for r in save.supply_routes:
		active_routes[str(r.get("craft_id", ""))] = true
	var route_defs := [
		["route:moth:wrens", 5, "moth", "Moth <-> Wren's Grotto (+2 Caldera Silk · 1.15x fast)"],
		["route:albatross:kiln", 6, "albatross", "Albatross <-> Kiln Bay (+2 Volcanic Ore · 1.0x std)"],
		["route:gannet:kiln", 7, "gannet", "Gannet Mk.II <-> Kiln Bay (+2 Volcanic Ore · 1.38x express)"],
		["route:sovereign:wrens", 8, "sovereign", "Sovereign-6 <-> Wren's Grotto (+4 Caldera Silk · 2x heavy haul)"],
	]
	for rd in route_defs:
		var aid := str(rd[0])
		var key_n := int(rd[1])
		var cid := str(rd[2])
		var desc := str(rd[3])
		var rtag := "RUNNING ✓" if active_routes.has(cid) else ("Dispatch AI Pilot" if cid in save.owned_craft else "Buy %s first" % str(BayFleet.spec_for(cid)["name"]))
		(_btns[aid] as Button).text = "[%d] %s — %s" % [key_n, desc, rtag]
