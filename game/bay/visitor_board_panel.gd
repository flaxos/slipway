extends PanelContainer
## Sprint P5 · Dark-iron & brass hardware modal for Visiting Seaplane Trades, Blueprints & Crew.

signal action_chosen(code: String)
signal close_requested()

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")

var _head_lbl: Label
var _status_lbl: Label
var _rows: Dictionary = {}
var _plate_ok: StyleBoxFlat
var _plate_off: StyleBoxFlat
var _plate_hover: StyleBoxFlat

func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -395
	offset_right = 395
	offset_top = -205
	offset_bottom = 205
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 14, 10, true))

	_plate_ok = UiCraft.make_plate_style(Color("#25453d", 0.96), Palette.VERDIGRIS, 8, 4, true, false)
	_plate_off = UiCraft.make_plate_style(Color(Palette.IRON_PANEL, 0.94), Palette.BRASS_DIM, 8, 4, false, false)
	_plate_hover = UiCraft.make_plate_style(Color(Palette.WALNUT, 0.99), Palette.BRASS_BRIGHT, 8, 4, false, false)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "HARBOUR VISITOR BOARD · TRADE, BLUEPRINTS & CREW"
	title.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	title.add_theme_font_size_override("font_size", 15)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	var close_b := Button.new()
	close_b.text = "T / Esc · Close"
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

	for i in BayVisitors.TRADES.size():
		var tr: Dictionary = BayVisitors.TRADES[i]
		_add_row(col, str(tr["id"]), "[%d] %s  ->  +%d scrip" % [i + 1, str(tr["label"]), int(tr["scrip"])])
	_add_row(col, "bp_tier2_social", "[4] Buy Tavern & Bunkhouse Blueprint (15 scrip)")
	_add_row(col, "hire_crew", "[5] Recruit Resident Harbour Specialist (20 scrip)")

	var job_hdr := Label.new()
	job_hdr.text = "CREW JOB BOARD · CLICK OR PRESS [6–8] TO REASSIGN"
	job_hdr.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	job_hdr.add_theme_font_size_override("font_size", 11)
	col.add_child(job_hdr)
	for ji in 3:
		_add_row(col, "job:%d" % ji, "[%d] Empty Crew Berth — Hire Resident above" % (6 + ji))

	_status_lbl = Label.new()
	_status_lbl.text = "Trade goods for Scrip (ONLY source of scrip!), unlock blueprints, and hire crew."
	_status_lbl.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	_status_lbl.add_theme_font_size_override("font_size", 11)
	col.add_child(_status_lbl)
	hide()

func _add_row(parent: Control, action_id: String, txt: String) -> void:
	var btn := Button.new()
	btn.text = txt
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_color_override("font_color", Palette.PARCHMENT)
	btn.add_theme_color_override("font_hover_color", Palette.BRASS_BRIGHT)
	btn.add_theme_stylebox_override("normal", _plate_ok)
	btn.add_theme_stylebox_override("hover", _plate_hover)
	btn.pressed.connect(func() -> void: action_chosen.emit(action_id))
	parent.add_child(btn)
	_rows[action_id] = btn

func set_status(msg: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg

func sync_from(save, visitors, bay_builder) -> void:
	if save == null or visitors == null:
		return
	var berths: int = visitors.max_berths(bay_builder)
	var hold_txt := " · Hold %d/%d" % [visitors.visitor_trades_done, BayVisitors.VISITOR_HOLD_TRADES] if visitors.visitor_state == "docked" else ""
	var v_lbl := "Docked: %s%s" % [visitors.current_captain_name(), hold_txt] if visitors.visitor_state == "docked" else ("Inbound: %s" % visitors.current_captain_name() if visitors.visitor_state == "approaching" else "Build Fuel Dock or Tavern to summon visitors")
	_head_lbl.text = "%s  ·  Scrip: %d  ·  Crew: %d/%d  ·  %s" % [
		BayVisitors.tier_label(save.tier), save.scrip, save.residents.size(), berths, v_lbl,
	]
	var live_trades: Array = visitors.active_trades(bay_builder)
	for i in live_trades.size():
		var tr: Dictionary = live_trades[i]
		var tid := str(tr["id"])
		var btn: Button = _rows[tid]
		var can: bool = (visitors.visitor_state == "docked")
		var ins: Dictionary = tr["inputs"]
		for k in ins:
			if int(save.resources.get(k, 0)) < int(ins[k]):
				can = false
		btn.text = "[%d] %s  ->  +%d scrip" % [i + 1, str(tr["label"]), int(tr["scrip"])]
		btn.add_theme_stylebox_override("normal", _plate_ok if can else _plate_off)
		btn.add_theme_color_override("font_color", Palette.PARCHMENT if can else Palette.PARCHMENT_DIM)

	var bp_owned: bool = ("tavern_hall" in save.unlocked_blueprints)
	var bp_btn: Button = _rows["bp_tier2_social"]
	bp_btn.text = "[4] Blueprint: Slipway Tavern & Crew Bunkhouse — %s" % ("OWNED ✓" if bp_owned else "15 scrip")
	var can_bp: bool = (not bp_owned) and int(save.scrip) >= 15
	bp_btn.add_theme_stylebox_override("normal", _plate_ok if can_bp else _plate_off)

	var crew_btn: Button = _rows["hire_crew"]
	var nxt: Dictionary = visitors.next_available_recruit(save)
	if nxt.is_empty():
		crew_btn.text = "[5] Crew Roster Full (All specialists hired ✓)"
		crew_btn.add_theme_stylebox_override("normal", _plate_off)
	else:
		var has_berth: bool = save.residents.size() < berths
		var price := int(nxt["cost_scrip"])
		var requirement := "%d scrip" % price if has_berth else "Build a Crew Bunkhouse for more berths"
		crew_btn.text = "[5] Hire %s · %s · %s" % [str(nxt["name"]), str(nxt["role"]), requirement]
		var can_h: bool = int(save.scrip) >= price and has_berth
		crew_btn.add_theme_stylebox_override("normal", _plate_ok if can_h else _plate_off)

	for ji in 3:
		var jb: Button = _rows["job:%d" % ji]
		if ji < save.residents.size():
			var r: Dictionary = save.residents[ji]
			var jid := BayVisitors.resident_job(r)
			var jlbl := str(BayVisitors.CREW_JOB_LABELS.get(jid, jid))
			var cst: Dictionary = visitors.crew_status_summary(ji)
			var umsg := str(cst.get("unreachable_msg", ""))
			var task_txt := str(cst.get("task", ""))
			if not umsg.is_empty():
				jb.text = "[%d] %s  ·  %s  ·  WARN: %s" % [6 + ji, str(r["name"]), jlbl, umsg]
				jb.add_theme_stylebox_override("normal", _plate_off)
				jb.add_theme_color_override("font_color", Color("#ffae52"))
			else:
				var extra := "  [%s]" % task_txt if not task_txt.is_empty() else ""
				jb.text = "[%d] %s  ·  %s%s" % [6 + ji, str(r["name"]), jlbl, extra]
				jb.add_theme_stylebox_override("normal", _plate_ok)
				jb.add_theme_color_override("font_color", Palette.PARCHMENT)
		else:
			jb.text = "[%d] Open Crew Berth (%d/%d filled)" % [6 + ji, save.residents.size(), berths]
			jb.add_theme_stylebox_override("normal", _plate_off)
			jb.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
