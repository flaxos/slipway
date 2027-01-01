extends PanelContainer
## Living Archipelago · Sprint 08 · Forged iron & brass Tier-5 Sky Harbour Mast,
## Finite Onboard Sky-Workshop, Vertical Mast Cargo Lift, Named Funded Bulk Buyers & Berth Panel.

signal action_chosen(action_id: String)
signal close_requested()

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")
const BaySkyHarbour = preload("res://game/bay/bay_sky_harbour.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const FrontierContent = preload("res://game/frontier/frontier_content.gd")

const DEFAULT_STATUS := "Keys [1-0] Mast, Onboard Workshop, Funded Buyers, Berths & Pad | [C] Cancel Loading · Tip: Sheltered 1-lot Skiff beats Airship on low volume."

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
	offset_left = -450
	offset_right = 450
	offset_top = -238
	offset_bottom = 238
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 16, 12, true))

	_plate_ok = UiCraft.make_plate_style(Color("#25453d", 0.96), Palette.VERDIGRIS, 10, 5, true, false)
	_plate_off = UiCraft.make_plate_style(Color(Palette.IRON_PANEL, 0.94), Palette.BRASS_DIM, 10, 5, false, false)
	_plate_warn = UiCraft.make_plate_style(Color("#4c3322", 0.96), Palette.AMBER_GLOW, 10, 5, true, false)
	_plate_hover = UiCraft.make_plate_style(Color(Palette.WALNUT, 0.99), Palette.BRASS_BRIGHT, 10, 5, false, false)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "TIER 5 SKY HARBOUR · MOORING MAST, ONBOARD WORKSHOP & BULK BUYERS"
	title.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	title.add_theme_font_size_override("font_size", 14)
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
	_head_lbl.add_theme_font_size_override("font_size", 11)
	col.add_child(_head_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.add_theme_color_override("font_color", Color("#f2d08b"))
	_sub_lbl.add_theme_font_size_override("font_size", 11)
	col.add_child(_sub_lbl)

	var ids := [
		"dock_toggle", "sky_smelt_bulk", "sky_rig_bulk", "start_charter",
		"board_carrier", "refit_broadsides", "refit_hangar_crane",
		"cycle_berth", "cycle_buyer", "pad_or_load",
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
	_status_lbl.add_theme_font_size_override("font_size", 11)
	col.add_child(_status_lbl)
	hide()

func reset_status() -> void:
	if _status_lbl != null:
		_status_lbl.text = DEFAULT_STATUS

func set_status(msg: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg

func sync_from(save, sky_harbour, bay_builder, pilot_on_carrier := false, clock := 150.0, near_active_berth := true) -> void:
	if save == null or sky_harbour == null:
		return
	var st: Dictionary = BaySkyHarbour.ensure_state(save)
	var berth_id: String = sky_harbour.active_berth_id(save)
	var binfo: Dictionary = sky_harbour.berth_info(berth_id, bay_builder, save)
	var berth_name: String = str(binfo.get("name", berth_id))
	var at_fr: bool = BaySkyHarbour.is_frontier_berth(berth_id)
	var fsid: String = str(binfo.get("site_id", ""))
	var fr_items: Dictionary = {}
	if at_fr:
		BayEngineering.sync_frontier_sites(save)
		fr_items = BayEngineering.rack_items(save, fsid)
	var windy: bool = BaySkyHarbour.is_wind_held(clock)
	var dst_lbl := "MOORED (%s)" % berth_name if sky_harbour.dock_state == "docked" else (
		"WIND HOLD (SQUALL)" if sky_harbour.dock_state == "wind_hold" else (
			"CLOSING ON MAST..." if sky_harbour.dock_state == "approaching" else "ON SKY PATROL"
		)
	)
	var stores: Dictionary = st["onboard_stores"]
	var onb_ore := int(stores.get("volcanic_ore", 0))
	var onb_silk := int(stores.get("caldera_silk", 0))
	var onb_scrap := int(stores.get("scrap", 0))
	var stores_txt: String = BaySkyHarbour.onboard_stores_summary(save)
	var pad_n := (st["pad_crates"] as Array).size()
	var lit: Dictionary = st["lift_in_transit"]
	var lift_txt := "Lift: IDLE"
	if bool(lit.get("active", false)):
		var hr := str(lit.get("held_reason", ""))
		if hr == "pad_full":
			lift_txt = "Lift: HELD (PAD FULL %d/%d)" % [pad_n, BaySkyHarbour.PAD_CAP]
		elif hr == "wind_hold":
			lift_txt = "Lift: WIND HOLD"
		else:
			lift_txt = "Lift: Lowering %s (%d%%)" % [str(lit.get("mat", "")).capitalize(), roundi(float(lit.get("progress", 0.0)) * 100.0)]
	_head_lbl.text = "Airship: %s  |  Onboard: %s  |  Fuel: %d Drums · Scrip: %d" % [
		dst_lbl, stores_txt, int(save.fuel_drums), int(save.scrip),
	]
	var ac: Dictionary = st["active_contract"]
	var job: Dictionary = st["workshop_job"]
	var job_txt := ("Workshop: %s %d%%" % [str(job.get("recipe_id", "")), roundi(float(job.get("progress", 0.0)) * 100.0)]) if bool(job.get("active", false)) else ("Workshop: Ready (Queue %d)" % (st["lift_out_queue"] as Array).size())
	var ac_txt := ("%s [%s %d%%%s]" % [str(ac.get("buyer_name", "")), str(ac.get("stage", "")).to_upper(), roundi(float(ac.get("progress", 0.0)) * 100.0), " WIND HOLD" if bool(ac.get("wind_held", false)) else ""]) if bool(ac.get("active", false)) else ("Contracts Settled: %d" % int(st.get("charters_completed", 0)))
	_sub_lbl.text = "%s  |  %s  |  Pad: %d/%d  |  %s" % [job_txt, lift_txt, pad_n, BaySkyHarbour.PAD_CAP, ac_txt]

	var docked: bool = (sky_harbour.dock_state == "docked")
	var b1 := _btns["dock_toggle"] as Button
	b1.text = "[1] %s" % ("Cast Off CSS Sovereign Dawn (Resume Sky Patrol)" if sky_harbour.dock_state != "patrol" else ("Hail CSS Sovereign Dawn -> %s%s" % [berth_name, " [WIND HOLD]" if windy else ""]))
	b1.add_theme_stylebox_override("normal", _plate_warn if windy else _plate_ok)

	var at_fl := (berth_id == "first_light")
	var ore_av := onb_ore + (int(save.resources.get("volcanic_ore", 0)) if at_fl else (int(fr_items.get("volcanic_ore", 0)) if at_fr else 0))
	var scr_av := onb_scrap + (int(save.resources.get("scrap", 0)) if at_fl else (int(fr_items.get("scrap", 0)) if at_fr else 0))
	var silk_av := onb_silk + (int(save.resources.get("caldera_silk", 0)) if at_fl else (int(fr_items.get("caldera_silk", 0)) if at_fr else 0))
	var can_smelt := docked and not bool(job.get("active", false)) and ore_av >= 2 and scr_av >= 1
	var b2 := _btns["sky_smelt_bulk"] as Button
	b2.text = "[2] Sky-Foundry Refit (2 Ore + 1 Scrap -> 4 Fittings + 3 Planks via Lift) — %s" % ("Start Forge" if can_smelt else ("Need 2 Ore + 1 Scrap" if docked else "Moor first"))
	b2.add_theme_stylebox_override("normal", _plate_ok if can_smelt else _plate_off)

	var can_rig := docked and not bool(job.get("active", false)) and silk_av >= 2
	var b3 := _btns["sky_rig_bulk"] as Button
	b3.text = "[3] Spin High-Alt Cordage (2 Silk -> 2 Rope + 4 Spools via Lift) — %s" % ("Spin Cordage" if can_rig else ("Need 2 Silk" if docked else "Moor first"))
	b3.add_theme_stylebox_override("normal", _plate_ok if can_rig else _plate_off)

	var sel_bid := str(st.get("selected_buyer_id", "orlov_factor"))
	var bspec: Dictionary = BaySkyHarbour.buyer_spec(sel_bid)
	var pay_now: int = sky_harbour.charter_payout(save, sel_bid)
	var b_bud := int((st["bulk_buyers"].get(sel_bid, {}) as Dictionary).get("budget", 0))
	var fee_s := "1 Drum" if int(save.fuel_drums) >= 1 else "%d scrip fee" % BaySkyHarbour.AIRSHIP_DISPATCH_FEE
	var crane_tag := " [+25%]" if "hangar_crane" in save.carrier_upgrades else ""
	var fr_mult_tag := (" [FR %d%%]" % roundi(FrontierContent.frontier_trade_multiplier(int(binfo.get("level", 0))) * 100.0)) if at_fr else ""
	var b4 := _btns["start_charter"] as Button
	if bool(ac.get("active", false)):
		b4.text = "[4] Bulk Buyer Active: %s (%s · %d%%) — [C] Cancel while loading" % [str(ac.get("buyer_name", "")), str(ac.get("stage", "")).to_upper(), roundi(float(ac.get("progress", 0.0)) * 100.0)]
		b4.add_theme_stylebox_override("normal", _plate_warn if bool(ac.get("wind_held", false)) else _plate_ok)
	else:
		var can_buy := docked and b_bud >= pay_now and (int(save.fuel_drums) >= 1 or int(save.scrip) >= BaySkyHarbour.AIRSHIP_DISPATCH_FEE)
		for ik in (bspec["items"] as Dictionary):
			var hv := int(stores.get(ik, 0)) + (int(save.resources.get(ik, 0)) if at_fl else (int(fr_items.get(ik, 0)) if at_fr else 0))
			if hv < int((bspec["items"] as Dictionary)[ik]):
				can_buy = false
		b4.text = "[4] Bulk Buyer %s (%s -> +%d scrip%s%s · %s · Budget %d scrip)%s" % [str(bspec["short"]), str(bspec["lot_label"]), pay_now, crane_tag, fr_mult_tag, fee_s, b_bud, " [BUDGET SPENT]" if b_bud < pay_now else (" [WIND HOLD]" if windy else "")]
		b4.add_theme_stylebox_override("normal", _plate_warn if (can_buy and windy) else (_plate_ok if can_buy else _plate_off))

	var b5 := _btns["board_carrier"] as Button
	var can_board_or_exit := docked and (pilot_on_carrier or near_active_berth)
	if pilot_on_carrier:
		b5.text = "[5] %s" % ("Orlov Crown Mast (No Foot Apron — Launch [E] or Shift Berth [8])" if berth_id == "orlov_berth" else "Ride Mast Lift Back to %s" % berth_name)
		b5.add_theme_stylebox_override("normal", _plate_ok if (docked and berth_id != "orlov_berth") else _plate_off)
	else:
		b5.text = "[5] %s" % ("Board Moored 310 m CSS Sovereign Dawn Flight Deck" if near_active_berth else "Sovereign Dawn at %s — Shift Berth [8] or Fly Out" % berth_name)
		b5.add_theme_stylebox_override("normal", _plate_ok if can_board_or_exit else _plate_off)

	var bs_sp: Dictionary = BaySkyHarbour.REFIT_SPECS["broadsides"]
	var cr_sp: Dictionary = BaySkyHarbour.REFIT_SPECS["hangar_crane"]
	var bs_done: bool = ("broadsides" in save.carrier_upgrades)
	var cr_done: bool = ("hangar_crane" in save.carrier_upgrades)
	(_btns["refit_broadsides"] as Button).text = "[6] Refit: %s (%s) — %s" % [str(bs_sp["name"]), str(bs_sp["summary"]), "INSTALLED" if bs_done else "%d scrip" % int(bs_sp["cost_scrip"])]
	(_btns["refit_broadsides"] as Button).add_theme_stylebox_override("normal", _plate_ok if (docked and not bs_done and int(save.scrip) >= int(bs_sp["cost_scrip"])) else _plate_off)
	(_btns["refit_hangar_crane"] as Button).text = "[7] Refit: %s (%s) — %s" % [str(cr_sp["name"]), str(cr_sp["summary"]), "INSTALLED" if cr_done else "%d scrip" % int(cr_sp["cost_scrip"])]
	(_btns["refit_hangar_crane"] as Button).add_theme_stylebox_override("normal", _plate_ok if (docked and not cr_done and int(save.scrip) >= int(cr_sp["cost_scrip"])) else _plate_off)

	(_btns["cycle_berth"] as Button).text = "[8] Switch Airship Berth (Current: %s -> Next Staffed Mast)" % berth_name
	(_btns["cycle_berth"] as Button).add_theme_stylebox_override("normal", _plate_ok)

	(_btns["cycle_buyer"] as Button).text = "[9] Switch Named Bulk Buyer (Current: %s · Budget %d scrip)" % [str(bspec["short"]), b_bud]
	(_btns["cycle_buyer"] as Button).add_theme_stylebox_override("normal", _plate_ok)

	var b0 := _btns["pad_or_load"] as Button
	if pad_n > 0:
		var pad_dst := "Frontier Rack" if at_fr else "Yard"
		b0.text = "[0] Collect Ground Pad Crate (+1 %s -> %s · %d/%d on pad)" % [str((st["pad_crates"] as Array)[0]).capitalize(), pad_dst, pad_n, BaySkyHarbour.PAD_CAP]
		b0.add_theme_stylebox_override("normal", _plate_warn if pad_n >= BaySkyHarbour.PAD_CAP else _plate_ok)
	else:
		var next_hoist := ""
		var pool_d: Dictionary = fr_items if at_fr else save.resources
		for hk in BaySkyHarbour.HOISTABLE_MATS:
			if int(pool_d.get(hk, 0)) >= 1:
				next_hoist = str(hk)
				break
		var src_lbl := "Frontier Rack" if at_fr else "Yard"
		if not next_hoist.is_empty():
			b0.text = "[0] Hoist +1 %s %s up 48 m Lift -> Onboard Stores" % [src_lbl, next_hoist.capitalize().replace("_", " ")]
		else:
			b0.text = "[0] Hoist %s Stores Aboard — No Local Stock Available" % src_lbl
		b0.add_theme_stylebox_override("normal", _plate_ok if (docked and (at_fl or at_fr) and not next_hoist.is_empty()) else _plate_off)
