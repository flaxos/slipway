extends PanelContainer
## Sprint P7 + Living Archipelago Sprint 01 · Dark-iron & burnished brass Neighbour Hub Board.
## Displays physical cargo aboard the docked vessel, Barnacle Jack's washer repair & stock-curve
## quotes, locked bids, finite timber lots, specialist recruits, and blueprints.

signal action_chosen(action_kind: String)
signal close_requested()

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")
const BayArchipelagoGrowth = preload("res://game/bay/bay_archipelago_growth.gd")

var _title_lbl: Label
var _sub_lbl: Label
var _manifest_lbl: Label
var _scrip_pill_lbl: Label
var _status_lbl: Label
var _btns: Dictionary = {}
var _btn_views: Dictionary = {}
var _plate_ok: StyleBoxFlat
var _plate_off: StyleBoxFlat
var _plate_hover: StyleBoxFlat
var _plate_bp: StyleBoxFlat
var _key_on: StyleBoxFlat
var _key_off: StyleBoxFlat

func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -500
	offset_right = 500
	offset_top = -282
	offset_bottom = 302
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 10, 8, true))

	_plate_ok = UiCraft.make_card_plate_style("ready", 10, 6)
	_plate_off = UiCraft.make_card_plate_style("neutral", 10, 6)
	_plate_hover = UiCraft.make_card_plate_style("hover", 10, 6)
	_plate_bp = UiCraft.make_card_plate_style("selected", 10, 6)
	_key_on = UiCraft.make_keycap_style(false, false)
	_key_off = UiCraft.make_keycap_style(false, true)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	add_child(col)

	# 1. WALNUT & BRASS PORT HEADER BAND
	var header_band := PanelContainer.new()
	header_band.add_theme_stylebox_override("panel", UiCraft.make_walnut_band_style(true, 14, 8))
	col.add_child(header_band)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	header_band.add_child(head)

	var head_left := VBoxContainer.new()
	head_left.add_theme_constant_override("separation", 3)
	head_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(head_left)

	_title_lbl = Label.new()
	_title_lbl.add_theme_color_override("font_color", Palette.PARCHMENT)
	_title_lbl.add_theme_font_size_override("font_size", 15)
	_title_lbl.clip_text = true
	_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head_left.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.clip_text = true
	_sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_sub_lbl.add_theme_color_override("font_color", Palette.SAND_GOLD)
	_sub_lbl.add_theme_font_size_override("font_size", 11)
	head_left.add_child(_sub_lbl)

	var head_right := HBoxContainer.new()
	head_right.add_theme_constant_override("separation", 8)
	head_right.alignment = BoxContainer.ALIGNMENT_END
	head.add_child(head_right)

	var scrip_well := PanelContainer.new()
	scrip_well.add_theme_stylebox_override("panel", UiCraft.make_tag_badge_style(Color("#0c1015", 0.96), Palette.BRASS_BRIGHT, 10, 4))
	head_right.add_child(scrip_well)
	_scrip_pill_lbl = Label.new()
	_scrip_pill_lbl.text = "● 0 SCRIP"
	_scrip_pill_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_scrip_pill_lbl.add_theme_color_override("font_color", Palette.AMBER_GLOW)
	_scrip_pill_lbl.add_theme_font_size_override("font_size", 12)
	scrip_well.add_child(_scrip_pill_lbl)

	var close_b := Button.new()
	close_b.text = "[F / Esc] Depart"
	close_b.focus_mode = Control.FOCUS_NONE
	close_b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_b.add_theme_font_size_override("font_size", 11)
	close_b.add_theme_color_override("font_color", Palette.PARCHMENT)
	close_b.add_theme_color_override("font_hover_color", Palette.BRASS_BRIGHT)
	close_b.add_theme_stylebox_override("normal", _plate_off)
	close_b.add_theme_stylebox_override("hover", _plate_hover)
	close_b.pressed.connect(func() -> void: close_requested.emit())
	head_right.add_child(close_b)

	# Vessel Hold Custody Strip
	var manifest_well := PanelContainer.new()
	manifest_well.add_theme_stylebox_override("panel", UiCraft.make_tag_badge_style(Color("#12161c", 0.94), Palette.BRASS_DIM, 10, 4))
	col.add_child(manifest_well)
	_manifest_lbl = Label.new()
	_manifest_lbl.clip_text = true
	_manifest_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_manifest_lbl.add_theme_color_override("font_color", Color("#ffd88a"))
	_manifest_lbl.add_theme_font_size_override("font_size", 12)
	manifest_well.add_child(_manifest_lbl)

	# 2. TWO-COLUMN STITCH RECESSED LEDGER BODY
	var body_cols := HBoxContainer.new()
	body_cols.add_theme_constant_override("separation", 12)
	body_cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body_cols)

	var left_well := PanelContainer.new()
	left_well.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_well.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_well.add_theme_stylebox_override("panel", UiCraft.make_recessed_style(12, 10, Palette.BRASS_DIM))
	body_cols.add_child(left_well)

	var left_col := VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 6)
	left_well.add_child(left_col)

	var left_kicker := Label.new()
	left_kicker.text = "⚓  FREIGHT EXCHANGE & MARKET QUOTES"
	left_kicker.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	left_kicker.add_theme_font_size_override("font_size", 11)
	left_col.add_child(left_kicker)
	var sep_l := ColorRect.new()
	sep_l.color = Color(Palette.BRASS_DIM, 0.55)
	sep_l.custom_minimum_size.y = 1
	left_col.add_child(sep_l)

	var left_scroll := ScrollContainer.new()
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_col.add_child(left_scroll)
	var left_btns := VBoxContainer.new()
	left_btns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_btns.add_theme_constant_override("separation", 5)
	left_scroll.add_child(left_btns)

	var right_well := PanelContainer.new()
	right_well.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_well.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_well.add_theme_stylebox_override("panel", UiCraft.make_recessed_style(12, 10, Palette.BRASS_DIM))
	body_cols.add_child(right_well)

	var right_col := VBoxContainer.new()
	right_col.add_theme_constant_override("separation", 6)
	right_well.add_child(right_col)

	var right_kicker := Label.new()
	right_kicker.text = "📐  BLUEPRINTS, SPECIALISTS & PORT WORKS"
	right_kicker.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	right_kicker.add_theme_font_size_override("font_size", 11)
	right_col.add_child(right_kicker)
	var sep_r := ColorRect.new()
	sep_r.color = Color(Palette.BRASS_DIM, 0.55)
	sep_r.custom_minimum_size.y = 1
	right_col.add_child(sep_r)

	# Highlighted Walnut Blueprint Card at top of Right Column
	var bp_card := PanelContainer.new()
	bp_card.add_theme_stylebox_override("panel", UiCraft.make_card_plate_style("walnut", 8, 6))
	right_col.add_child(bp_card)
	var bp_box := VBoxContainer.new()
	bp_box.add_theme_constant_override("separation", 4)
	bp_card.add_child(bp_box)
	var bp_tag := Label.new()
	bp_tag.text = "REGIONAL ENGINEERING CHARTER"
	bp_tag.add_theme_color_override("font_color", Palette.SAND_GOLD)
	bp_tag.add_theme_font_size_override("font_size", 9)
	bp_box.add_child(bp_tag)

	var right_scroll := ScrollContainer.new()
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_col.add_child(right_scroll)
	var right_btns := VBoxContainer.new()
	right_btns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_btns.add_theme_constant_override("separation", 5)
	right_scroll.add_child(right_btns)

	var left_ids := ["specialty", "trade", "lock_quote", "sell_industrial", "urgent_dispatch"]
	for aid in ["specialty", "trade", "blueprint", "recruit", "lock_quote", "repair_frame", "kiln_divert", "kiln_fuel", "raft_spare", "raft_tender_vote", "raft_biofuel", "sell_industrial", "urgent_dispatch"]:
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 40)
		btn.clip_text = true
		btn.add_theme_font_size_override("font_size", 1)
		btn.add_theme_color_override("font_color", Color(0, 0, 0, 0))
		btn.add_theme_color_override("font_hover_color", Color(0, 0, 0, 0))
		btn.add_theme_color_override("font_pressed_color", Color(0, 0, 0, 0))
		btn.add_theme_stylebox_override("normal", _plate_ok)
		btn.add_theme_stylebox_override("hover", _plate_hover)
		btn.add_theme_stylebox_override("pressed", _plate_bp)
		btn.pressed.connect(func() -> void: action_chosen.emit(aid))

		var bm := MarginContainer.new()
		bm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bm.add_theme_constant_override("margin_left", 8)
		bm.add_theme_constant_override("margin_right", 8)
		bm.add_theme_constant_override("margin_top", 4)
		bm.add_theme_constant_override("margin_bottom", 5)
		bm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(bm)

		var brow := HBoxContainer.new()
		brow.add_theme_constant_override("separation", 8)
		brow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bm.add_child(brow)

		var kbox := PanelContainer.new()
		kbox.add_theme_stylebox_override("panel", _key_on)
		kbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		kbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		brow.add_child(kbox)

		var klbl := Label.new()
		klbl.text = "1"
		klbl.add_theme_color_override("font_color", Palette.AMBER_GLOW)
		klbl.add_theme_font_size_override("font_size", 11)
		klbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kbox.add_child(klbl)

		var blbl := Label.new()
		blbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		blbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		blbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		blbl.add_theme_color_override("font_color", Palette.PARCHMENT)
		blbl.add_theme_font_size_override("font_size", 11)
		blbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		brow.add_child(blbl)

		if aid == "blueprint":
			bp_box.add_child(btn)
		elif aid in left_ids:
			left_btns.add_child(btn)
		else:
			right_btns.add_child(btn)
		_btns[aid] = btn
		_btn_views[aid] = {"kbox": kbox, "klbl": klbl, "body": blbl}

	# 3. WALNUT & BRASS FOOTER BAND
	var footer_band := PanelContainer.new()
	footer_band.add_theme_stylebox_override("panel", UiCraft.make_walnut_band_style(false, 14, 6))
	col.add_child(footer_band)

	_status_lbl = Label.new()
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.clip_text = true
	_status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_lbl.text = "Press [1-5] for Cargo Load, Delivery Sale, Blueprint, Crew Recruit, or Quote Lock · [F / Esc] Depart."
	_status_lbl.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	_status_lbl.add_theme_font_size_override("font_size", 11)
	footer_band.add_child(_status_lbl)
	hide()

func set_status(msg: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg

func _has_aboard(aboard: Dictionary, req: Dictionary) -> bool:
	for k in req:
		if int(aboard.get(k, 0)) < int(req[k]):
			return false
	return true

func sync_from(hub: Dictionary, save, berths: int, clock := -1.0, vehicle := "", hubs_ref = null) -> void:
	if hub.is_empty() or save == null:
		return
	var hid: String = str(hub["id"])
	var is_jacks := (hid == "jacks")
	var is_wrens := (hid == "wrens")
	var is_kiln := (hid == "kiln")
	var is_orlov := (hid == "orlov")
	var is_raft := (hid == "far_lantern")
	var is_bellwater := (hid == "bellwater")
	var is_blackwater := (hid == "blackwater")
	var pay_info: Dictionary = {}
	if hubs_ref != null:
		pay_info = hubs_ref.trade_payout(hid, clock, save)
	else:
		var tmp := NeighbourHubs.new()
		pay_info = tmp.trade_payout(hid, clock, save)
		tmp.free()
	var high_d: bool = bool(pay_info.get("high_demand", false))
	var hd_tag := "  ·  ★ HIGH DEMAND" if high_d else ""
	var d_lvl := int(pay_info.get("district_level", BayArchipelagoGrowth.district_level(save, hid)))
	var b_mult := float(pay_info.get("budget_mult", BayArchipelagoGrowth.budget_multiplier(save, hid)))
	var lv_tag := "  ·  LV %d (%.0f%%)" % [d_lvl, b_mult * 100.0] if d_lvl > 0 else ""
	_title_lbl.text = "⚓  %s  ·  %s%s%s" % [str(hub["name"]).to_upper(), str(hub["subtitle"]), lv_tag, hd_tag]
	if _scrip_pill_lbl != null:
		_scrip_pill_lbl.text = "● %d SCRIP" % int(save.scrip)

	var orders := int(pay_info.get("open_orders", 0))
	var budget := int(pay_info.get("budget", 0))
	var next_s := ceili(NeighbourHubs.next_review_seconds(save, hid, maxf(0.0, clock)))
	if is_jacks:
		var rep := bool(pay_info.get("washer_repaired", false))
		var lots := int(pay_info.get("timber_lots", 1))
		var cap := int(pay_info.get("timber_cap", 2))
		var w_txt := "Washer: RUNNING (2/shift)" if rep else "Washer: BROKEN (1/shift — deliver 1 Fitting!)"
		_sub_lbl.text = "Scrip: %d · %s · Pad: %d/%d · Orders: %d · Budget: %d · Shift: %dm%02ds" % [
			save.scrip, w_txt, lots, cap, orders, budget, next_s / 60, next_s % 60
		]
	elif is_wrens:
		var slots := int(pay_info.get("silk_lots", 2))
		var broken := bool(pay_info.get("frame_broken", false))
		var weavers := int(pay_info.get("weavers_active", 2))
		var f_txt := "Frame: SERVICE DUE (1/shift)" if broken else "Frame: RUNNING (%d/shift)" % (2 if weavers >= 2 else weavers)
		_sub_lbl.text = "Scrip: %d · Silk Rack: %d/4 · Weavers: %d/2 · %s · Orders: %d · Budget: %d · Shift: %dm%02ds" % [
			save.scrip, slots, weavers, f_txt, orders, budget, next_s / 60, next_s % 60
		]
	elif is_kiln:
		var rep_k := bool(pay_info.get("pump_repaired", false))
		var ob := int(pay_info.get("ore_bins", 2))
		var div_k := bool(pay_info.get("fuel_divert", false))
		var hd_n := int(pay_info.get("fuel_hulk_drums", 2))
		var rate_k := (3 if div_k else 4) if rep_k else 2
		var p_txt := "Pump: RUNNING (%d ore/shift)" % rate_k if rep_k else "Pump: QUIET (%d ore/shift — tow casting or bring 2 Ft+1 Br)" % rate_k
		_sub_lbl.text = "Scrip: %d · %s · Ore Bins: %d/4 · Hulk: %d drums · Orders: %d · Budget: %d · Shift: %dm%02ds" % [
			save.scrip, p_txt, ob, hd_n, orders, budget, next_s / 60, next_s % 60
		]
	elif is_orlov:
		var aw_n := int(pay_info.get("awnings_built", 0))
		var sp_n := int(pay_info.get("specialty_lots", 2))
		_sub_lbl.text = "Scrip: %d · Silk Awnings: %d/4 · Vault Silk: %d/3 · Orders: %d · Budget: %d · Shift: %dm%02ds" % [
			save.scrip, aw_n, sp_n, orders, budget, next_s / 60, next_s % 60
		]
	elif is_raft:
		var prio_s := str(pay_info.get("berth_priority", "unassigned"))
		var p2_on := bool(pay_info.get("second_pontoon", false))
		var berth_txt := "BOTH LIVE (2nd Pontoon)" if p2_on else ("FERRY" if prio_s == "ferry" else ("TENDER" if prio_s == "tender" else "UNDECIDED"))
		var rf_n := int(pay_info.get("reef_baskets", 2))
		var ts_n := int(pay_info.get("tender_spares", 0))
		_sub_lbl.text = "Scrip: %d · Wide Berth: %s · Reef Fish: %d/6 · Spares: %d · Orders: %d · Budget: %d · Shift: %dm%02ds" % [
			save.scrip, berth_txt, rf_n, ts_n, orders, budget, next_s / 60, next_s % 60
		]
	elif is_bellwater:
		var sl_n := int(pay_info.get("stock_lots", 2))
		_sub_lbl.text = "Scrip: %d · Strait Provisions: %d/4 · Alt Silk Buyer · Orders: %d · Budget: %d · Shift: %dm%02ds" % [
			save.scrip, sl_n, orders, budget, next_s / 60, next_s % 60
		]
	elif is_blackwater:
		var bl_n := int(pay_info.get("salvage_lots", 2))
		_sub_lbl.text = "Scrip: %d · Optional Salvage Lots: %d/3 · Orders: %d · Budget: %d · Shift: %dm%02ds" % [
			save.scrip, bl_n, orders, budget, next_s / 60, next_s % 60
		]
	else:
		var r: Dictionary = save.resources
		_sub_lbl.text = "Scrip: %d  ·  Crew: %d/%d  ·  Home Silk: %d  ·  Ore: %d  ·  Brass: %d" % [
			save.scrip, save.residents.size(), berths,
			int(r.get("caldera_silk", 0)), int(r.get("volcanic_ore", 0)), int(r.get("brass", 0)),
		]

	var vname := NeighbourHubs.vehicle_label(vehicle) if not vehicle.is_empty() else "No Vessel"
	var aboard: Dictionary = save.vehicle_items(vehicle) if not vehicle.is_empty() else {}
	var manifest := NeighbourHubs.vehicle_manifest_label(save, vehicle) if not vehicle.is_empty() else ""
	var units := NeighbourHubs.vehicle_cargo_count(save, vehicle) if not vehicle.is_empty() else 0
	if manifest.is_empty():
		_manifest_lbl.text = "Aboard %s (0/%d): EMPTY — load outbound exports at First Light Loading Edge [L]." % [vname, NeighbourHubs.VEHICLE_CARGO_CAP]
	else:
		_manifest_lbl.text = "Aboard %s (%d/%d): %s" % [vname, units, NeighbourHubs.VEHICLE_CARGO_CAP, manifest]

	var sp: Dictionary = hub["specialty"]
	var tr: Dictionary = hub["trade"]
	var bp: Dictionary = hub["blueprint"]
	var rc: Dictionary = hub["recruit"]
	var inbound_hid: String = save.vehicle_inbound_hub(vehicle) if not vehicle.is_empty() else ""
	var sp_btn: Button = _btns["specialty"]
	var sp_req: Dictionary = sp["cost"]
	if is_wrens:
		sp_req = {} if not bool(pay_info.get("sample_claimed", false)) else {"planks": 2}
	var sp_cost_ok := _has_aboard(aboard, sp_req)
	var sp_lots_ok := (not is_jacks or int(pay_info.get("timber_lots", 1)) > 0) \
		and (not is_wrens or int(pay_info.get("silk_lots", 2)) > 0) \
		and (not is_kiln or (int(pay_info.get("ore_bins", 2)) >= 2 and int(save.scrip) >= NeighbourHubs.KILN_ORE_LOT_PRICE and units + 2 <= NeighbourHubs.VEHICLE_CARGO_CAP)) \
		and (not is_orlov or int(pay_info.get("specialty_lots", 2)) > 0) \
		and (not is_bellwater or int(pay_info.get("stock_lots", 2)) > 0) \
		and (not is_blackwater or int(pay_info.get("salvage_lots", 2)) > 0)
	var kiln_inb_ok := is_kiln and (inbound_hid.is_empty() or inbound_hid == "kiln")
	var sp_ready := (not vehicle.is_empty()) and (inbound_hid.is_empty() or kiln_inb_ok) and sp_cost_ok and sp_lots_ok
	if not inbound_hid.is_empty() and not kiln_inb_ok:
		var inb_items: Dictionary = (save.vehicle_cargo.get(vehicle, {}) as Dictionary).get("inbound_items", {})
		var inb_lbl := NeighbourHubs.format_items(inb_items) if not inb_items.is_empty() else manifest
		sp_btn.text = "[1] Inbound Aboard · %s · Unload at First Light Wharf" % inb_lbl
	elif is_jacks:
		var lots_left := int(pay_info.get("timber_lots", 1))
		sp_btn.text = "[1] %s  [%d lot%s on pad]" % [str(sp["label"]), lots_left, "" if lots_left == 1 else "s"]
	elif is_wrens:
		var s_left := int(pay_info.get("silk_lots", 2))
		if s_left <= 0:
			sp_btn.text = "[1] Drying Rack Empty (0 silk lots — wait next shift or service frame [6])"
		elif not bool(pay_info.get("sample_claimed", false)):
			sp_btn.text = "[1] Claim First Caldera Silk Sample (+2 Silk · Once per company) [%d lot%s]" % [s_left, "" if s_left == 1 else "s"]
		else:
			sp_btn.text = "[1] Trade 2 Planks aboard -> +2 Caldera Silk [%d lot%s on drying rack]" % [s_left, "" if s_left == 1 else "s"]
	elif is_kiln:
		var ob_n := int(pay_info.get("ore_bins", 2))
		if ob_n < 2:
			sp_btn.text = "[1] Ore Bins Waiting (%d/4 ore — need 2 for full order; wait next shift)" % ob_n
		else:
			sp_btn.text = "[1] Buy 2 Volcanic Ore (12 scrip) [%d/4 ore in marked bins]" % ob_n
	elif is_orlov:
		sp_btn.text = "[1] %s  [%d/3 vault lots]" % [str(sp["label"]), int(pay_info.get("specialty_lots", 2))]
	elif is_raft:
		sp_btn.text = "[1] Barter Raft Rigging Loft: 2 Driftwood aboard -> +2 Rope"
	elif is_bellwater:
		sp_btn.text = "[1] %s  [%d/4 lots]" % [str(sp["label"]), int(pay_info.get("stock_lots", 2))]
	elif is_blackwater:
		sp_btn.text = "[1] %s  [%d/3 relic lots]" % [str(sp["label"]), int(pay_info.get("salvage_lots", 2))]
	else:
		sp_btn.text = "[1] %s" % str(sp["label"])
	sp_btn.add_theme_stylebox_override("normal", _plate_ok if sp_ready else _plate_off)

	var tr_btn: Button = _btns["trade"]
	var live_scrip: int = int(pay_info.get("payout", int(tr["scrip"])))
	var tr_aboard_ok := (not vehicle.is_empty()) and _has_aboard(aboard, tr["inputs"])
	var tr_order_ok := (orders > 0 and budget >= live_scrip)
	var lock_txt := " [LOCKED %ds]" % ceili(float(pay_info.get("expires_in", 0.0))) if bool(pay_info.get("locked", false)) else " [Stock %d/%d]" % [int(pay_info.get("stock_pos", 2)), int(pay_info.get("target", 4))]
	var tr_lbl := "%s -> +%d scrip%s" % [str(tr["label"]).get_slice("(", 0).strip_edges(), live_scrip, lock_txt]
	if is_jacks:
		tr_lbl = "Deliver 1 Brass Fitting aboard -> +%d scrip%s" % [live_scrip, lock_txt]
	elif is_wrens:
		tr_lbl = "Deliver 2 Milled Planks aboard -> +%d scrip%s" % [live_scrip, lock_txt]
	elif is_kiln:
		tr_lbl = "Deliver 2 Scrap + 1 Fitting aboard -> +%d scrip%s" % [live_scrip, lock_txt]
	elif is_orlov:
		tr_lbl = "Deliver 2 Caldera Silk aboard -> +%d scrip (+1 Awning)%s" % [live_scrip, lock_txt]
	elif is_raft:
		tr_lbl = "Deliver 1 Brass Fitting aboard -> +%d scrip%s" % [live_scrip, lock_txt]
	elif is_bellwater:
		tr_lbl = "Deliver 2 Caldera Silk aboard -> +%d scrip (Alt Buyer)%s" % [live_scrip, lock_txt]
	elif is_blackwater:
		tr_lbl = "Deliver 2 Volcanic Ore aboard -> +%d scrip%s" % [live_scrip, lock_txt]
	tr_btn.text = "[2] %s" % tr_lbl
	tr_btn.add_theme_stylebox_override("normal", _plate_ok if (tr_aboard_ok and tr_order_ok) else _plate_off)

	var bp_owned: bool = true
	for uid in bp["unlocks"]:
		if not str(uid) in save.unlocked_blueprints:
			bp_owned = false
	var bp_btn: Button = _btns["blueprint"]
	if bp_owned and not ("hangar_slip" in save.unlocked_blueprints):
		bp_btn.text = "[3] %s — OWNED ✓ (Next: Twin Hangar Plans at Wren's Grotto · 20 scrip)" % str(bp["label"])
	else:
		bp_btn.text = "[3] %s — %s" % [str(bp["label"]), "OWNED ✓" if bp_owned else "%d scrip" % int(bp["cost_scrip"])]
	bp_btn.add_theme_stylebox_override("normal", _plate_bp if (not bp_owned and save.scrip >= int(bp["cost_scrip"])) else _plate_off)

	var rec_owned := false
	for res in save.residents:
		if str(res.get("id", "")) == str(rc["id"]):
			rec_owned = true
	var rc_btn: Button = _btns["recruit"]
	var lin_note := " (Note: Sora weaves 1/shift)" if (is_wrens and not rec_owned) else ""
	rc_btn.text = "[4] Recruit %s (%s) — %s%s" % [str(rc["name"]), str(rc["role"]), "HIRED ✓" if rec_owned else "%d scrip" % int(rc["cost_scrip"]), lin_note]
	rc_btn.add_theme_stylebox_override("normal", _plate_ok if (not rec_owned and save.scrip >= int(rc["cost_scrip"]) and save.residents.size() < berths) else _plate_off)

	var lq_btn: Button = _btns["lock_quote"]
	lq_btn.visible = true
	var locked := bool(pay_info.get("locked", false))
	var can_lock := (not locked) and orders > 0 and budget >= live_scrip
	if is_wrens:
		var r_txt := " + 1 Silk Reserved" if int(pay_info.get("reserved_silk", 0)) > 0 else ""
		lq_btn.text = "[5] %s" % ("Paired Order Locked at %d scrip%s (%ds left)" % [live_scrip, r_txt, ceili(float(pay_info.get("expires_in", 0.0)))] if locked else "Lock Paired Plank/Silk Order (%d scrip & reserve silk · 180s)" % live_scrip)
	else:
		lq_btn.text = "[5] %s" % ("Quote Locked at %d scrip (%ds left · rain extends +60s)" % [live_scrip, ceili(float(pay_info.get("expires_in", 0.0)))] if locked else "Lock Current %s Quote (%d scrip for 180s)" % [str(hub["name"]), live_scrip])
	lq_btn.add_theme_stylebox_override("normal", _plate_ok if can_lock else _plate_off)

	var rf_btn: Button = _btns["repair_frame"]
	rf_btn.visible = is_wrens or is_kiln or is_raft or is_orlov or is_bellwater
	if is_wrens:
		var broken := bool(pay_info.get("frame_broken", false))
		var wv_n := int(pay_info.get("weavers_active", 2))
		var needs_srv := broken or int(pay_info.get("shifts_since_repair", 0)) > 0 or not bool(pay_info.get("refurbished", false))
		var has_fit := (not vehicle.is_empty()) and int(aboard.get("fittings", 0)) >= 1
		var fee := mini(NeighbourHubs.WRENS_REPAIR_PAYOUT, budget)
		var srv_lbl := "Repair Loom Frame (1 Fitting aboard -> Restores %d/shift & +%d scrip)" % [wv_n, fee] if broken else "Tune Loom Frame (1 Fitting aboard -> Resets wear, +1 silk & +%d scrip)" % fee
		rf_btn.text = "[6] %s" % (srv_lbl if needs_srv else "Loom Frame Serviced ✓ (%d silk lot%s/shift)" % [wv_n, "" if wv_n == 1 else "s"])
		rf_btn.add_theme_stylebox_override("normal", _plate_ok if (needs_srv and has_fit) else _plate_off)
	elif is_kiln:
		var kt_h: Dictionary = save.kiln_tow
		var towing_c := str(kt_h.get("casting_state", "floating")) == "towed" and str(kt_h.get("towed_by", "")) == vehicle
		var cpos_a: Variant = kt_h.get("pos", [1037.0, 0.9, -257.0])
		var cast_dist := Vector2(float(cpos_a[0]) - 1149.0, float(cpos_a[2]) + 261.0).length() if (cpos_a is Array and (cpos_a as Array).size() == 3) else 999.0
		var cast_in_range := towing_c and cast_dist <= 59.5
		var rep_p := bool(pay_info.get("pump_repaired", false))
		var has_local := (not vehicle.is_empty()) and int(aboard.get("fittings", 0)) >= 2 and int(aboard.get("brass", 0)) >= 1
		var p_fee := mini(NeighbourHubs.KILN_PUMP_PAYOUT, budget)
		if towing_c:
			if not cast_in_range:
				rf_btn.text = "[6] Tow Casting Closer to Ada's Slip (%.0fm away — within 46m required)" % cast_dist
				rf_btn.add_theme_stylebox_override("normal", _plate_off)
			elif not rep_p:
				rf_btn.text = "[6] Deliver Towed Feed-Pump Casting -> Restore 4 Ore/Shift & +%d scrip" % p_fee
				rf_btn.add_theme_stylebox_override("normal", _plate_ok)
			else:
				var spare_ok := (inbound_hid.is_empty() or inbound_hid == "kiln") and units + 3 <= NeighbourHubs.VEHICLE_CARGO_CAP
				rf_btn.text = "[6] %s" % ("Deliver Spare Towed Casting -> Dismantle (+2 Fittings, +1 Brass aboard)" if spare_ok else "Spare Casting Ready (free 3 cargo slots aboard to haul parts)")
				rf_btn.add_theme_stylebox_override("normal", _plate_ok if spare_ok else _plate_off)
		elif not rep_p:
			rf_btn.text = "[6] Cast Replacement Feed Pump (2 Fittings + 1 Brass aboard -> 4 Ore/Shift & +%d scrip)" % p_fee
			rf_btn.add_theme_stylebox_override("normal", _plate_ok if has_local else _plate_off)
		else:
			rf_btn.text = "[6] Ada's Feed Pump RUNNING ✓ (Flywheel & Ore Incline online)"
			rf_btn.add_theme_stylebox_override("normal", _plate_off)
	elif is_raft:
		var prio_r := str(pay_info.get("berth_priority", "unassigned"))
		var p2_r := bool(pay_info.get("second_pontoon", false))
		var set_sh := int(pay_info.get("priority_set_shift", 0))
		if p2_r:
			rf_btn.text = "[6] Wide Berth: PUBLIC FERRY LIVE ✓ (2nd Pontoon Built)"
			rf_btn.add_theme_stylebox_override("normal", _plate_off)
		elif prio_r == "ferry":
			rf_btn.text = "[6] Wide Berth: PUBLIC FERRY ACTIVE ✓ (Commuters + Boosted Kitchen)"
			rf_btn.add_theme_stylebox_override("normal", _plate_off)
		else:
			var can_ferry := (prio_r == "unassigned") or (int(save.shift_index) >= set_sh + 1)
			rf_btn.text = "[6] Reserve Wide Berth -> Public Ferry (Commuters + Meals Market)" if can_ferry else "[6] Switch to Public Ferry (Locked on TENDER until next shift)"
			rf_btn.add_theme_stylebox_override("normal", _plate_ok if can_ferry else _plate_off)
	elif is_orlov or is_bellwater:
		var td_avail := int(pay_info.get("tanker_drums", 0))
		var can_tanker := (not vehicle.is_empty()) and (inbound_hid.is_empty() or inbound_hid == hid) and units < NeighbourHubs.VEHICLE_CARGO_CAP and td_avail > 0 and int(save.scrip) >= NeighbourHubs.TANKER_FUEL_DRUM_PRICE
		rf_btn.text = "[6] Coastal Tanker Tender: Buy Fuel Drums (%d scrip/drum · %d/4 left)" % [NeighbourHubs.TANKER_FUEL_DRUM_PRICE, td_avail]
		rf_btn.add_theme_stylebox_override("normal", _plate_ok if can_tanker else _plate_off)

	var kd_btn: Button = _btns["kiln_divert"]
	var kf_btn: Button = _btns["kiln_fuel"]
	var rs_btn: Button = _btns["raft_spare"]
	var rt_btn: Button = _btns["raft_tender_vote"]
	kd_btn.visible = is_kiln or is_raft
	kf_btn.visible = is_kiln or is_raft
	rs_btn.visible = is_raft
	rt_btn.visible = is_raft
	if is_kiln:
		var div_on := bool(pay_info.get("fuel_divert", false))
		var rep_p2 := bool(pay_info.get("pump_repaired", false))
		var ore_r := (3 if div_on else 4) if rep_p2 else 2
		if not rep_p2 and not div_on:
			kd_btn.text = "[7] Bitumen-Shale Retort (Restore Ada's Feed Pump first [6])"
			kd_btn.add_theme_stylebox_override("normal", _plate_off)
		else:
			kd_btn.text = "[7] Bitumen-Shale Retort: %s (Next shift: %d ore bins%s)" % ["ON -> Turn OFF" if div_on else "OFF -> Allocate 1 Hoist Shift -> +4 Fuel Drums", ore_r, " & +4 drums" if div_on else ""]
			kd_btn.add_theme_stylebox_override("normal", _plate_ok)
		var hd_avail := int(pay_info.get("fuel_hulk_drums", 0))
		var can_fuel_k := (not vehicle.is_empty()) and (inbound_hid.is_empty() or inbound_hid == "kiln") and units < NeighbourHubs.VEHICLE_CARGO_CAP and hd_avail > 0 and int(save.scrip) >= NeighbourHubs.KILN_FUEL_DRUM_PRICE
		kf_btn.text = "[8] Load Sealed Fuel Drums from Hulk (4 scrip/drum · %d on hulk)" % hd_avail
		kf_btn.add_theme_stylebox_override("normal", _plate_ok if can_fuel_k else _plate_off)
	elif is_raft:
		var p2_b := bool(pay_info.get("second_pontoon", false))
		var has_p2 := (not vehicle.is_empty()) and _has_aboard(aboard, {"planks": 2, "driftwood": 2, "fittings": 1})
		var p2_fee := mini(NeighbourHubs.FAR_LANTERN_PONTOON_PAYOUT, budget)
		if p2_b:
			kd_btn.text = "[7] Second Pontoon Berth MOORED ✓ (Zero berth queue!)"
			kd_btn.add_theme_stylebox_override("normal", _plate_off)
		else:
			kd_btn.text = "[7] Moor Second Pontoon (2 Planks + 2 Wood + 1 Fitting aboard -> Both Berths + %d scrip)" % p2_fee
			kd_btn.add_theme_stylebox_override("normal", _plate_ok if has_p2 else _plate_off)
		var fish_pay := int(pay_info.get("fish_kitchen_payout", NeighbourHubs.FAR_LANTERN_FISH_BASE))
		var has_fish := (not vehicle.is_empty()) and int(aboard.get("fish_baskets", 0)) >= 1 and budget >= fish_pay
		kf_btn.text = "[8] Deliver 1 Fish Basket to Common Kitchen -> +%d scrip%s" % [fish_pay, " (Meals/Ferry Boost!)" if fish_pay > NeighbourHubs.FAR_LANTERN_FISH_BASE else ""]
		kf_btn.add_theme_stylebox_override("normal", _plate_ok if has_fish else _plate_off)
		var spares_n := int(pay_info.get("tender_spares", 0))
		var has_sc := (not vehicle.is_empty()) and int(aboard.get("scrap", 0)) >= 2 and spares_n > 0 and (inbound_hid.is_empty() or inbound_hid == "far_lantern")
		rs_btn.text = "[9] Repair Tender Barter: 2 Scrap aboard -> +1 Fitting (%d spare%s stocked)" % [spares_n, "" if spares_n == 1 else "s"]
		rs_btn.add_theme_stylebox_override("normal", _plate_ok if has_sc else _plate_off)
		var prio_t := str(pay_info.get("berth_priority", "unassigned"))
		var set_sh_t := int(pay_info.get("priority_set_shift", 0))
		if p2_b:
			rt_btn.text = "[0] 2nd Pontoon: REPAIR TENDER LIVE ✓ (Spares + Cheap Repairs)"
			rt_btn.add_theme_stylebox_override("normal", _plate_off)
		elif prio_t == "tender":
			rt_btn.text = "[0] Wide Berth: REPAIR TENDER ACTIVE ✓ (Spares + 0-Scrap Repairs)"
			rt_btn.add_theme_stylebox_override("normal", _plate_off)
		else:
			var can_tender := (prio_t == "unassigned") or (int(save.shift_index) >= set_sh_t + 1)
			rt_btn.text = "[0] Reserve Wide Berth -> Repair Tender (Spares + 0-Scrap Repairs)" if can_tender else "[0] Switch to Repair Tender (Locked on FERRY until next shift)"
			rt_btn.add_theme_stylebox_override("normal", _plate_ok if can_tender else _plate_off)

	var rb_btn: Button = _btns["raft_biofuel"]
	rb_btn.visible = is_raft
	if is_raft:
		var bf_left := int(pay_info.get("biofuel_drums_left", 0))
		var can_bf := (not vehicle.is_empty()) and int(aboard.get("fish_baskets", 0)) >= 2 and bf_left >= 2 and (inbound_hid.is_empty() or inbound_hid in ["far_lantern", "atoll"])
		rb_btn.text = "[P] Fish-Oil Biofuel Press: 2 Fish Baskets aboard -> +2 Biofuel Drums (%d/4 left)" % bf_left
		rb_btn.add_theme_stylebox_override("normal", _plate_ok if can_bf else _plate_off)

	var si_btn: Button = _btns["sell_industrial"]
	var ind_dem: Array = NeighbourHubs.HUB_INDUSTRIAL_DEMAND.get(hid, []) as Array
	si_btn.visible = not ind_dem.is_empty()
	if not ind_dem.is_empty():
		var best_m := ""
		var best_q := 0
		for dm in ind_dem:
			var q_ab := int(aboard.get(str(dm), 0))
			if q_ab > 0:
				best_m = str(dm)
				best_q = q_ab
				break
		if not best_m.is_empty():
			var iq: Dictionary = hubs_ref.industrial_quote(save, hid, best_m, clock) if hubs_ref != null else {"unit_price": int(NeighbourHubs.INDUSTRIAL_BASE_PRICES.get(best_m, 12))}
			var up_i := maxi(1, int(iq.get("unit_price", 12)))
			var sell_q := mini(best_q, maxi(1, budget / up_i))
			var tot_i := up_i * sell_q
			var ok_i := orders > 0 and budget >= up_i
			var partial_tag := " (of %d aboard · budget cap)" % best_q if sell_q < best_q else ""
			si_btn.text = "[I] Sell %d %s%s -> +%d scrip (%d/ea · Industrial Market)" % [sell_q, best_m.replace("_", " ").capitalize(), partial_tag, tot_i, up_i]
			si_btn.add_theme_stylebox_override("normal", _plate_ok if ok_i else _plate_off)
		else:
			var d_names: Array[String] = []
			for dm2 in ind_dem:
				d_names.append(str(dm2).replace("_", " ").capitalize())
			si_btn.text = "[I] Industrial Buyer: Bring %s aboard to sell" % ", ".join(d_names)
			si_btn.add_theme_stylebox_override("normal", _plate_off)

	var ud_btn: Button = _btns["urgent_dispatch"]
	var udisp := BayArchipelagoGrowth.active_urgent_dispatch(save, maxf(0.0, clock))
	var show_ud := not udisp.is_empty() and str(udisp.get("hub_id", "")) == hid
	ud_btn.visible = show_ud
	if show_ud:
		var ud_done := bool(udisp.get("done", false))
		var ud_req: Dictionary = udisp.get("inputs", {}) as Dictionary
		var ud_air_ok := (not bool(udisp.get("requires_aircraft", false))) or vehicle == "craft"
		var ud_ready := (not ud_done) and (not vehicle.is_empty()) and ud_air_ok and _has_aboard(aboard, ud_req)
		if ud_done:
			ud_btn.text = "[U] URGENT AIR DISPATCH FULFILLED ✓ (Next island dispatch on shift rollover)"
		elif not ud_air_ok and vehicle == "skiff":
			ud_btn.text = "[U] %s -> +%d scrip (Seaplane/Airship required across %.0fm sea)" % [str(udisp["label"]), int(udisp["scrip"]), float(udisp["distance_m"])]
		else:
			ud_btn.text = "[U] %s -> +%d scrip (+3t District Growth)" % [str(udisp["label"]), int(udisp["scrip"])]
		ud_btn.add_theme_stylebox_override("normal", _plate_ok if ud_ready else _plate_off)

	for aid_v in _btns:
		var b_v: Button = _btns[aid_v]
		if not b_v.visible:
			continue
		var vw_h: Dictionary = _btn_views.get(aid_v, {})
		if vw_h.is_empty():
			continue
		var raw_t := b_v.text
		var k_s := "?"
		var body_s := raw_t
		if raw_t.begins_with("["):
			var rb := raw_t.find("]")
			if rb > 1:
				k_s = raw_t.substr(1, rb - 1)
				body_s = raw_t.substr(rb + 1).strip_edges()
		var is_active_plate := (b_v.get_theme_stylebox("normal") != _plate_off)
		(vw_h["klbl"] as Label).text = k_s
		(vw_h["klbl"] as Label).add_theme_color_override("font_color", Palette.AMBER_GLOW if is_active_plate else Palette.PARCHMENT_DIM)
		(vw_h["kbox"] as PanelContainer).add_theme_stylebox_override("panel", _key_on if is_active_plate else _key_off)
		(vw_h["body"] as Label).text = body_s
		(vw_h["body"] as Label).add_theme_color_override("font_color", Palette.PARCHMENT if is_active_plate else Palette.PARCHMENT_DIM)
		b_v.tooltip_text = raw_t

	if _status_lbl != null and _status_lbl.text.begins_with("Physical custody active:"):
		var u_suf := " · [U] Urgent Air Dispatch." if show_ud else "."
		if is_kiln:
			_status_lbl.text = "Keys [1-8, I%s]: Ore · Parts · Charter · Recruit · Lock · Pump · Retort · Fuel · Industrial%s" % [", U" if show_ud else "", u_suf]
		elif is_wrens:
			_status_lbl.text = "Keys [1-6, I%s]: Silk · Plank Sale · Hangar · Recruit · Paired Lock · Loom Service · Industrial%s" % [", U" if show_ud else "", u_suf]
		elif is_raft:
			_status_lbl.text = "Keys [1-0, P, I%s]: Rig · Delivery · Plans · Recruit · Lock · Ferry · Pontoon · Kitchen · Spare · Tender · Biofuel · Industrial%s" % [", U" if show_ud else "", u_suf]
		elif is_orlov or is_bellwater:
			_status_lbl.text = "Keys [1-6, I%s]: Cargo Load · Delivery Sale · Blueprint · Recruit · Lock Quote · Tanker Fuel · Industrial%s" % [", U" if show_ud else "", u_suf]
		else:
			_status_lbl.text = "Keys [1-5, I%s]: Cargo Load · Delivery Sale · Blueprint · Crew Recruit · Quote Lock · Industrial%s" % [", U" if show_ud else "", u_suf]
