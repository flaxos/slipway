extends PanelContainer
## Lanternmouth Bay · Sprint LB-4 · Interactive Harbour Trade, Shortage Import,
## Return-Voyage Charter Selection & Staging Rack <-> Vessel Cargo Panel.
## Opened via [F] at Lantern Basin Harbour Desk (foot, boat, or seaplane).

signal action_chosen(action_id: String)
signal close_requested()

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")
const LanternmouthController = preload("res://game/lanternmouth/lanternmouth_controller.gd")

const DEFAULT_STATUS := "Keys [1-5] Export · [6-8] Import Shortages · [Q/W] Sign Harbour Charter · [9/0] Load Rack -> Craft/Skiff · [F/Esc] Close"
const LOAD_MATS := ["volcanic_ore", "ingot_metal", "planks", "fittings", "driftwood", "reinforced_cable", "coal_coke", "caldera_silk"]

var _head_lbl: Label
var _sub_lbl: Label
var _btns: Dictionary = {}
var _plate_ok: StyleBoxFlat
var _plate_off: StyleBoxFlat
var _plate_warn: StyleBoxFlat
var _plate_hover: StyleBoxFlat
var _status_lbl: Label

func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -460
	offset_right = 460
	offset_top = -270
	offset_bottom = 270
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 16, 12, true))

	_plate_ok = UiCraft.make_plate_style(Color("#25453d", 0.96), Palette.VERDIGRIS, 10, 4, true, false)
	_plate_off = UiCraft.make_plate_style(Color(Palette.IRON_PANEL, 0.94), Palette.BRASS_DIM, 10, 4, false, false)
	_plate_warn = UiCraft.make_plate_style(Color("#4c3322", 0.96), Palette.AMBER_GLOW, 10, 4, true, false)
	_plate_hover = UiCraft.make_plate_style(Color(Palette.WALNUT, 0.99), Palette.BRASS_BRIGHT, 10, 4, false, false)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "LANTERNMOUTH BAY · HARBOUR TRADE, CHARTER & CARGO DESK"
	title.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	title.add_theme_font_size_override("font_size", 14)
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

	_head_lbl = Label.new()
	_head_lbl.add_theme_color_override("font_color", Color("#b8e6d2"))
	_head_lbl.add_theme_font_size_override("font_size", 11)
	col.add_child(_head_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.add_theme_color_override("font_color", Color("#f2d08b"))
	_sub_lbl.add_theme_font_size_override("font_size", 11)
	col.add_child(_sub_lbl)

	var ids := [
		"charter:quarry_foundry",
		"charter:timber_fishery",
		"trade:export_quarry_ore",
		"trade:export_ingot_metal",
		"trade:export_timber_planks",
		"trade:export_fish_catch",
		"trade:export_harbour_hardware",
		"trade:import_coal_coke",
		"trade:import_caldera_silk",
		"trade:import_fuel_drums",
		"load:craft",
		"load:skiff",
	]
	for aid in ids:
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 11)
		btn.add_theme_color_override("font_color", Palette.PARCHMENT)
		btn.add_theme_color_override("font_hover_color", Palette.BRASS_BRIGHT)
		btn.add_theme_stylebox_override("normal", _plate_ok)
		btn.add_theme_stylebox_override("hover", _plate_hover)
		btn.pressed.connect(func() -> void: action_chosen.emit(aid))
		col.add_child(btn)
		_btns[aid] = btn

	_status_lbl = Label.new()
	_status_lbl.text = DEFAULT_STATUS
	_status_lbl.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	_status_lbl.add_theme_font_size_override("font_size", 10)
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_status_lbl)
	hide()

func reset_status() -> void:
	if _status_lbl != null:
		_status_lbl.text = DEFAULT_STATUS

func set_status(msg: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg if not msg.is_empty() else DEFAULT_STATUS

static func next_loadable_rack_mat(save) -> String:
	if save == null:
		return ""
	BayEngineering.sync_frontier_sites(save)
	var fsid := BayEngineering.frontier_site_id(LanternmouthTerrain.CHUNK_ID)
	var ritems: Dictionary = BayEngineering.rack_items(save, fsid)
	for m in LOAD_MATS:
		if int(ritems.get(m, 0)) > 0:
			return m
	for k in ritems:
		if int(ritems[k]) > 0:
			return str(k)
	return ""

func sync_from(save) -> void:
	if save == null or _head_lbl == null:
		return
	BayEngineering.sync_frontier_sites(save)
	var fsid := BayEngineering.frontier_site_id(LanternmouthTerrain.CHUNK_ID)
	var stg := LanternmouthController.harbour_stage(save)
	var cp := LanternmouthController.active_charter_path(save)
	var real := LanternmouthController.is_charter_realized(save)
	var blk := LanternmouthController.is_raid_blockaded(save)
	var rk_cnt := BayEngineering.rack_total_count(save, fsid)
	var c_str := "UNDECIDED"
	if cp == "quarry_foundry":
		c_str = "OCHRE IRONWORKS (REALIZED)" if real else "OCHRE IRONWORKS (DEPART >1.8km & RETURN)"
	elif cp == "timber_fishery":
		c_str = "CEDARSTRAND GUILD (REALIZED)" if real else "CEDARSTRAND GUILD (DEPART >1.8km & RETURN)"
	_head_lbl.text = "Stage %d/3 · Scrip: %d · Staging Rack: %d/%d · Fish: %d · Fuel Drums: %d" % [
		stg, int(save.scrip), rk_cnt, BayEngineering.RACK_CAP, int(save.fish_baskets), int(save.fuel_drums)
	]
	_sub_lbl.text = "CORSAIR BLOCKADE — Mend with local Tier-1 kit (1 Driftwood + 1 Scrap) to resume trade!" if blk else ("Active Harbour Charter: %s  ·  %s" % [c_str, LanternmouthController.next_stage_requirement_text(save)])

	var b_qf: Button = _btns["charter:quarry_foundry"]
	b_qf.text = "[Q] Sign Ochre Ironworks Charter · +30%% Ore/Ingots, +1 Lot, -25%% Coke, Smelter Annex%s" % (" [ACTIVE]" if cp == "quarry_foundry" else "")
	b_qf.add_theme_stylebox_override("normal", _plate_ok if cp == "quarry_foundry" else _plate_warn)

	var b_tf: Button = _btns["charter:timber_fishery"]
	b_tf.text = "[W] Sign Cedarstrand Maritime Guild Charter · +30%% Planks/Fish, +2 Harvests, -25%% Silk, +3 scrip Skycar%s" % (" [ACTIVE]" if cp == "timber_fishery" else "")
	b_tf.add_theme_stylebox_override("normal", _plate_ok if cp == "timber_fishery" else _plate_warn)

	var order_keys := [
		["1", "export_quarry_ore"],
		["2", "export_ingot_metal"],
		["3", "export_timber_planks"],
		["4", "export_fish_catch"],
		["5", "export_harbour_hardware"],
		["6", "import_coal_coke"],
		["7", "import_caldera_silk"],
		["8", "import_fuel_drums"],
	]
	for ent in order_keys:
		var hk := str(ent[0])
		var oid := str(ent[1])
		var sp: Dictionary = LanternmouthController.TRADE_ORDERS[oid] as Dictionary
		var price := LanternmouthController.trade_order_price(save, oid)
		var rem := LanternmouthController.trade_order_remaining(save, oid)
		var item := str(sp["item"])
		var qty := int(sp["qty"])
		var btn: Button = _btns["trade:" + oid]
		if str(sp["kind"]) == "export":
			var have := LanternmouthController._available_local_stock(save, item)
			var ok_e := (not blk) and rem > 0 and have >= qty
			btn.text = "[%s] %s -> %s · +%d scrip  (Local: %d/%d · %d left)" % [hk, str(sp["label"]), str(sp["buyer"]), price, have, qty, rem]
			btn.add_theme_stylebox_override("normal", _plate_ok if ok_e else _plate_off)
		else:
			var ok_i := (not blk) and rem > 0 and int(save.scrip) >= price
			btn.text = "[%s] %s from %s · -%d scrip  (%d left)" % [hk, str(sp["label"]), str(sp["buyer"]), price, rem]
			btn.add_theme_stylebox_override("normal", _plate_ok if ok_i else _plate_off)

	var next_m := next_loadable_rack_mat(save)
	var m_lbl := next_m.capitalize().replace("_", " ") if not next_m.is_empty() else "Rack Empty"
	var craft_here := BayEngineering.is_vehicle_at_site(save, "craft", fsid)
	var skiff_here := BayEngineering.is_vehicle_at_site(save, "skiff", fsid)
	var b_lc: Button = _btns["load:craft"]
	b_lc.text = "[9] Load 1 %s from Staging Rack -> Docked Seaplane (%s)" % [m_lbl, "AT BAY" if craft_here else "NOT AT LANTERNMOUTH"]
	b_lc.add_theme_stylebox_override("normal", _plate_ok if (craft_here and not next_m.is_empty()) else _plate_off)

	var b_ls: Button = _btns["load:skiff"]
	b_ls.text = "[0] Load 1 %s from Staging Rack -> Docked Harbour Skiff (%s)" % [m_lbl, "AT BAY" if skiff_here else "NOT AT LANTERNMOUTH"]
	b_ls.add_theme_stylebox_override("normal", _plate_ok if (skiff_here and not next_m.is_empty()) else _plate_off)
