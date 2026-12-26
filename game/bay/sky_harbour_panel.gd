extends PanelContainer
## Sprint P10 · Forged iron & brass Tier-5 Sky Harbour Mast, Airship Workshop & Bulk Charter Panel.

signal action_chosen(action_id: String)
signal close_requested()

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")
const BaySkyHarbour = preload("res://game/bay/bay_sky_harbour.gd")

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
	offset_top = -260
	offset_bottom = 260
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
	title.text = "TIER 5 SKY HARBOUR · MOORING MAST & CSS SOVEREIGN DAWN"
	title.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	title.add_theme_font_size_override("font_size", 15)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	var close_b := Button.new()
	close_b.text = "K / Esc · Close"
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

	var ids := ["dock_toggle", "sky_smelt_bulk", "sky_rig_bulk", "start_charter", "board_carrier", "refit_broadsides", "refit_hangar_crane"]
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
	_status_lbl.text = "Moor CSS Sovereign Dawn at First Light Mast for Sky-Foundry, Bulk Charters, Deck Boarding & [6-7] Flagship Refits."
	_status_lbl.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	_status_lbl.add_theme_font_size_override("font_size", 11)
	col.add_child(_status_lbl)
	hide()

func set_status(msg: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg

func sync_from(save, sky_harbour, bay_builder, pilot_on_carrier := false) -> void:
	if save == null or sky_harbour == null:
		return
	var st := "MOORED AT MAST" if sky_harbour.dock_state == "docked" else ("CLOSING ON MAST..." if sky_harbour.dock_state == "approaching" else "ON SKY PATROL")
	var ch_txt := ("CHARTER %d%%" % roundi(sky_harbour.charter_progress * 100.0)) if sky_harbour.charter_active else ("Charters: %d" % sky_harbour.charters_completed)
	_head_lbl.text = "Airship: %s  ·  %s  ·  Ore: %d  Silk: %d  ·  Scrip: %d" % [
		st, ch_txt, int(save.resources.get("volcanic_ore", 0)), int(save.resources.get("caldera_silk", 0)), save.scrip,
	]
	(_btns["dock_toggle"] as Button).text = "[1] %s" % ("Cast Off CSS Sovereign Dawn (Resume Sky Patrol)" if sky_harbour.dock_state == "docked" else "Hail & Dock CSS Sovereign Dawn to Mast")
	(_btns["sky_smelt_bulk"] as Button).text = "[2] Sky-Foundry Refit (2 Volcanic Ore + 1 Scrap -> +4 Fittings + 3 Planks)"
	(_btns["sky_rig_bulk"] as Button).text = "[3] Spin High-Alt Cordage (2 Caldera Silk -> +4 Cable Spools + 2 Rope)"
	var pay_now: int = sky_harbour.charter_payout(save)
	var crane_tag := " [+25% Crane]" if "hangar_crane" in save.carrier_upgrades else ""
	(_btns["start_charter"] as Button).text = "[4] Bulk Archipelago Charter (1 Caldera Silk + 1 Volcanic Ore -> +%d scrip%s)" % [pay_now, crane_tag]
	(_btns["board_carrier"] as Button).text = "[5] %s" % ("Ride Mast Lift Back to First Light Wharf" if pilot_on_carrier else "Board Moored 310 m CSS Sovereign Dawn Flight Deck")
	var bs_sp: Dictionary = BaySkyHarbour.REFIT_SPECS["broadsides"]
	var cr_sp: Dictionary = BaySkyHarbour.REFIT_SPECS["hangar_crane"]
	var bs_done: bool = ("broadsides" in save.carrier_upgrades)
	var cr_done: bool = ("hangar_crane" in save.carrier_upgrades)
	(_btns["refit_broadsides"] as Button).text = "[6] Refit: %s (%s) — %s" % [str(bs_sp["name"]), str(bs_sp["summary"]), "INSTALLED ✓" if bs_done else "%d scrip" % int(bs_sp["cost_scrip"])]
	(_btns["refit_hangar_crane"] as Button).text = "[7] Refit: %s (%s) — %s" % [str(cr_sp["name"]), str(cr_sp["summary"]), "INSTALLED ✓" if cr_done else "%d scrip" % int(cr_sp["cost_scrip"])]
