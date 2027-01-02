extends Control
## Sprint MP-1 · Forged Dark-Iron & Burnished Brass Harbour Pause, Multi-Slot Logbook & Backup Menu (`Esc`).
## Provides:
##  - Instant simulation pause (`Esc`) with engine-drone ducking
##  - Manual Save (`[S]`), Timestamped Backup Snapshots (`[B]`, `user://backups/`), & Save & Quit
##  - Explicit 2-step Corrupt-Logbook Recovery (`[R] Archive Corrupt File & Enable Saving`)
##  - 3 Harbour Logbook Slots (`Slot 1 = user://slipway-bay-v1.json`, `Slot 2`, `Slot 3`) with live hot-swap & 2-click New Harbour (auto-backups existing slot!)
##  - 2-click Backup Snapshot Restore
##  - Quick Company Hub Navigation Grid (`Chart [M]`, `Harbour [T]`, `Civic [J]`, `Fleet [G]`, `Sky [K]`, `Cargo [L]`, `Build [B]`, `Settings [F1]`)

signal action_chosen(action_id: String)
signal close_requested()

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")

var _scrim: ColorRect
var _card: PanelContainer
var _subtitle_lbl: Label
var _status_lbl: Label
var _recover_btn: Button
var _save_now_btn: Button
var _backup_btn: Button
var _boss_toggle_btn: Button
var _boss_crate_btn: Button
var _slot_cards: Array[Dictionary] = []
var _backup_rows: Array[Dictionary] = []
var _no_backups_lbl: Label

var _armed_new_slot := 0
var _armed_restore_path := ""

var _plate_normal: StyleBoxFlat
var _plate_hover: StyleBoxFlat
var _plate_active: StyleBoxFlat
var _plate_warn: StyleBoxFlat
var _plate_danger: StyleBoxFlat

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_scrim = ColorRect.new()
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.03, 0.04, 0.06, 0.66)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_scrim)

	_plate_normal = UiCraft.make_plate_style(Color(Palette.IRON_PANEL, 0.97), Palette.BRASS_DIM, 10, 5, false, false)
	_plate_hover = UiCraft.make_plate_style(Color(Palette.WALNUT, 0.99), Palette.BRASS_BRIGHT, 10, 5, false, false)
	_plate_active = UiCraft.make_plate_style(Color("#23423a", 0.98), Palette.VERDIGRIS, 10, 5, true, false)
	_plate_warn = UiCraft.make_plate_style(Color("#4c3219", 0.99), Palette.AMBER_GLOW, 10, 5, true, false)
	_plate_danger = UiCraft.make_plate_style(Color("#4f1f1c", 0.99), Color("#ff7566"), 10, 5, true, true)

	_card = PanelContainer.new()
	_card.anchor_left = 0.5
	_card.anchor_right = 0.5
	_card.anchor_top = 0.5
	_card.anchor_bottom = 0.5
	_card.offset_left = -484
	_card.offset_right = 484
	_card.offset_top = -300
	_card.offset_bottom = 300
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 18, 14, true))
	add_child(_card)

	var root_col := VBoxContainer.new()
	root_col.add_theme_constant_override("separation", 8)
	_card.add_child(root_col)

	# Header
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	root_col.add_child(head)

	var title_col := VBoxContainer.new()
	title_col.add_theme_constant_override("separation", 2)
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_col)

	_lbl(title_col, "HARBOUR PAUSED  ·  LOGBOOKS & COMPANY LEDGER", 16, Palette.BRASS_BRIGHT)
	_subtitle_lbl = _lbl(title_col, "Slot 1 · First Light Bay", 11, Palette.VERDIGRIS)

	var resume_top := _make_btn("[Esc]  Resume Harbour", _plate_active)
	resume_top.custom_minimum_size = Vector2(174, 32)
	resume_top.pressed.connect(func() -> void: close_requested.emit())
	head.add_child(resume_top)

	_status_lbl = _lbl(root_col, "Simulation paused. Save manually, create a snapshot, switch harbour slots, or jump to any company screen.", 11, Color("#bfd8cc"))
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# Main 2-column body
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_col.add_child(body)

	# LEFT COLUMN: Session Actions + Quick Company Hub Navigation
	var left_frame := PanelContainer.new()
	left_frame.custom_minimum_size = Vector2(364, 0)
	left_frame.add_theme_stylebox_override("panel", UiCraft.make_recessed_style(12, 10, Palette.BRASS_DIM))
	body.add_child(left_frame)

	var left_scroll := ScrollContainer.new()
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_frame.add_child(left_scroll)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 5)
	left_scroll.add_child(left_col)

	_lbl(left_col, "SESSION & SAVE CONTROLS", 12, Palette.BRASS_BRIGHT)

	_recover_btn = _make_btn("[R]  Archive Corrupt Logbook (.bak) & Enable Saving", _plate_danger)
	_recover_btn.visible = false
	_recover_btn.pressed.connect(func() -> void:
		_clear_armed()
		action_chosen.emit("archive_corrupt")
	)
	left_col.add_child(_recover_btn)

	_save_now_btn = _make_btn("[S]  Save Harbour Logbook Now", _plate_active)
	_save_now_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_save_now_btn.pressed.connect(func() -> void:
		_clear_armed()
		action_chosen.emit("save_now")
	)
	left_col.add_child(_save_now_btn)

	_backup_btn = _make_btn("[B]  Create Timestamped Backup Snapshot", _plate_normal)
	_backup_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_backup_btn.pressed.connect(func() -> void:
		_clear_armed()
		action_chosen.emit("create_backup")
	)
	left_col.add_child(_backup_btn)

	var boss_row := HBoxContainer.new()
	boss_row.add_theme_constant_override("separation", 6)
	left_col.add_child(boss_row)

	_boss_toggle_btn = _make_btn("[F8] ★ Boss: OFF", _plate_normal)
	_boss_toggle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boss_toggle_btn.tooltip_text = "Toggle Boss Mode [F8]: Free Build & All Blueprints Unlocked"
	_boss_toggle_btn.pressed.connect(func() -> void:
		_clear_armed()
		action_chosen.emit("toggle_boss")
	)
	boss_row.add_child(_boss_toggle_btn)

	_boss_crate_btn = _make_btn("★ Supply Crate", _plate_warn)
	_boss_crate_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boss_crate_btn.tooltip_text = "Grant +24 of all build/craft materials, +12 spools, +8 fuel, all blueprints & +200 scrip"
	_boss_crate_btn.pressed.connect(func() -> void:
		_clear_armed()
		action_chosen.emit("boss_supply_crate")
	)
	boss_row.add_child(_boss_crate_btn)

	left_col.add_child(HSeparator.new())
	_lbl(left_col, "QUICK COMPANY SCREENS", 12, Palette.BRASS_BRIGHT)

	var nav_grid := GridContainer.new()
	nav_grid.columns = 2
	nav_grid.add_theme_constant_override("h_separation", 6)
	nav_grid.add_theme_constant_override("v_separation", 6)
	left_col.add_child(nav_grid)

	var nav_defs := [
		{"id": "open:map", "label": "[M] Archipelago Chart"},
		{"id": "open:visitors", "label": "[T] Visitors & Crew"},
		{"id": "open:timetable", "label": "[J] Timetable & Civic"},
		{"id": "open:fleet", "label": "[G] Fleet Hangar"},
		{"id": "open:sky", "label": "[K] Sky Harbour"},
		{"id": "open:cargo", "label": "[L] Cargo & Stockpiles"},
		{"id": "open:build", "label": "[B] Build Kit Mode"},
		{"id": "open:settings", "label": "[F1] Controls & Axes"},
	]
	for nd in nav_defs:
		var nb := _make_btn(str(nd["label"]), _plate_normal)
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var act := str(nd["id"])
		nb.pressed.connect(func() -> void:
			_clear_armed()
			action_chosen.emit(act)
		)
		nav_grid.add_child(nb)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(spacer)

	left_col.add_child(HSeparator.new())
	var quit_btn := _make_btn("Save & Quit to Desktop", _plate_warn)
	quit_btn.pressed.connect(func() -> void:
		_clear_armed()
		action_chosen.emit("save_and_quit")
	)
	left_col.add_child(quit_btn)

	# RIGHT COLUMN: 3 Harbour Logbook Slots + Snapshot Restore
	var right_frame := PanelContainer.new()
	right_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_frame.add_theme_stylebox_override("panel", UiCraft.make_recessed_style(12, 10, Palette.BRASS_DIM))
	body.add_child(right_frame)

	var right_col := VBoxContainer.new()
	right_col.add_theme_constant_override("separation", 7)
	right_frame.add_child(right_col)

	_lbl(right_col, "HARBOUR LOGBOOK SLOTS (1–3)", 12, Palette.BRASS_BRIGHT)

	for s_i in range(1, 4):
		var scard := PanelContainer.new()
		scard.add_theme_stylebox_override("panel", UiCraft.make_recessed_style(10, 7, Palette.BRASS_DIM))
		right_col.add_child(scard)
		var scol := VBoxContainer.new()
		scol.add_theme_constant_override("separation", 4)
		scard.add_child(scol)

		var stitle := _lbl(scol, "SLOT %d" % s_i, 12, Palette.BRASS_BRIGHT)
		var smeta := _lbl(scol, "Empty Logbook Slot", 11, Palette.PARCHMENT_DIM)

		var sbtns := HBoxContainer.new()
		sbtns.add_theme_constant_override("separation", 6)
		scol.add_child(sbtns)

		var load_b := _make_btn("[%d] Load Slot %d" % [s_i, s_i], _plate_normal)
		load_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var slot_num := s_i
		load_b.pressed.connect(func() -> void:
			_clear_armed()
			action_chosen.emit("load_slot:%d" % slot_num)
		)
		sbtns.add_child(load_b)

		var new_b := _make_btn("New Harbour...", _plate_normal)
		new_b.pressed.connect(func() -> void: _on_new_slot_clicked(slot_num))
		sbtns.add_child(new_b)

		_slot_cards.append({
			"slot": s_i, "panel": scard, "title": stitle, "meta": smeta,
			"load_btn": load_b, "new_btn": new_b,
		})

	right_col.add_child(HSeparator.new())
	_lbl(right_col, "RECENT BACKUP SNAPSHOTS (user://backups/)", 12, Palette.BRASS_BRIGHT)
	_no_backups_lbl = _lbl(right_col, "No snapshots yet — press [B] to create a timestamped backup.", 11, Palette.PARCHMENT_DIM)

	for b_i in 4:
		var brow := HBoxContainer.new()
		brow.add_theme_constant_override("separation", 6)
		brow.visible = false
		right_col.add_child(brow)
		var blbl := _lbl(brow, "", 10, Palette.PARCHMENT)
		blbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		blbl.clip_text = true
		blbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var rbtn := _make_btn("Restore", _plate_normal)
		rbtn.custom_minimum_size = Vector2(138, 24)
		var row_idx := b_i
		rbtn.pressed.connect(func() -> void: _on_restore_clicked(row_idx))
		brow.add_child(rbtn)
		_backup_rows.append({"row": brow, "label": blbl, "btn": rbtn, "path": ""})

	hide()

func _clear_armed() -> void:
	_armed_new_slot = 0
	_armed_restore_path = ""

func _on_new_slot_clicked(slot_num: int) -> void:
	_armed_restore_path = ""
	if _armed_new_slot != slot_num:
		_armed_new_slot = slot_num
		_refresh_armed_buttons()
		set_status("Click 'Confirm New Harbour' again to start fresh in Slot %d (any existing valid logbook will be backed up automatically)." % slot_num, Palette.AMBER_GLOW)
		return
	_armed_new_slot = 0
	action_chosen.emit("new_slot:%d" % slot_num)

func _on_restore_clicked(row_idx: int) -> void:
	if row_idx < 0 or row_idx >= _backup_rows.size():
		return
	var bpath := str(_backup_rows[row_idx]["path"])
	if bpath.is_empty():
		return
	_armed_new_slot = 0
	if _armed_restore_path != bpath:
		_armed_restore_path = bpath
		_refresh_armed_buttons()
		set_status("Click 'Confirm Restore' again to restore '%s' into the active slot (current progress backed up first)." % bpath.get_file(), Palette.AMBER_GLOW)
		return
	_armed_restore_path = ""
	action_chosen.emit("restore_backup:" + bpath)

func _refresh_armed_buttons() -> void:
	for sc in _slot_cards:
		var s_num := int(sc["slot"])
		var nb := sc["new_btn"] as Button
		if _armed_new_slot == s_num:
			nb.text = "Confirm New Harbour!"
			nb.add_theme_stylebox_override("normal", _plate_danger)
		else:
			nb.text = "New Harbour..."
			nb.add_theme_stylebox_override("normal", _plate_normal)
	for br in _backup_rows:
		var rb := br["btn"] as Button
		var bp := str(br["path"])
		if not bp.is_empty() and _armed_restore_path == bp:
			rb.text = "Confirm Restore!"
			rb.add_theme_stylebox_override("normal", _plate_warn)
		else:
			rb.text = "Restore"
			rb.add_theme_stylebox_override("normal", _plate_normal)

func set_status(msg: String, col := Color("#bfd8cc")) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)

static func _format_backup_summary(binfo: Dictionary, tier_names: Dictionary) -> String:
	var raw_name := str(binfo.get("name", "backup.json")).trim_suffix(".json")
	var parts := raw_name.split("-")
	var slot_lbl := "Snapshot"
	var tag_lbl := "backup"
	var time_lbl := ""
	if parts.size() >= 4 and parts[0].begins_with("slot"):
		slot_lbl = "Slot " + parts[0].trim_prefix("slot")
		# parts: ["slot2", "pre", "newgame", "20261231", "020459", "4746"] or ["slot2", "manual", "20261231", "020459", "4731"]
		var ts_idx := -1
		for pi in range(1, parts.size()):
			if parts[pi].length() == 8 and parts[pi].is_valid_int():
				ts_idx = pi
				break
		if ts_idx > 1:
			tag_lbl = "-".join(parts.slice(1, ts_idx))
		if ts_idx >= 0 and ts_idx + 1 < parts.size() and parts[ts_idx + 1].length() == 6:
			var hm := parts[ts_idx + 1]
			time_lbl = " %s:%s:%s" % [hm.substr(0, 2), hm.substr(2, 2), hm.substr(4, 2)]
	var t_raw_b := str(binfo.get("tier", "derelict_cove"))
	var t_full := str(tier_names.get(t_raw_b, t_raw_b.capitalize().replace("_", " ")))
	var t_short := t_full.get_slice(" · ", 0) if t_full.find(" · ") >= 0 else t_full
	return "%s (%s%s) · %s · %d scrip · %d Crew · %d Built" % [
		slot_lbl, tag_lbl, time_lbl, t_short,
		int(binfo.get("scrip", 0)), int(binfo.get("residents", 0)), int(binfo.get("pieces", 0)),
	]

func sync_from(active_slot: int, save_blocked: bool, no_save: bool, last_saved_age_s: int, slot_summaries: Array, backups: Array, tier_names: Dictionary, boss_mode := false) -> void:
	_clear_armed()
	if _boss_toggle_btn != null:
		_boss_toggle_btn.text = "[F8] ★ Boss: ON (Free)" if boss_mode else "[F8] ★ Boss: OFF"
		_boss_toggle_btn.add_theme_stylebox_override("normal", _plate_warn if boss_mode else _plate_normal)
		_boss_toggle_btn.add_theme_color_override("font_color", Palette.LANTERN if boss_mode else Palette.PARCHMENT)
	if _recover_btn != null:
		_recover_btn.visible = save_blocked and not no_save
	if _save_now_btn != null:
		_save_now_btn.disabled = no_save or save_blocked
		_save_now_btn.text = "[S]  Save Disabled (--no-save)" if no_save else ("[S]  Saving Blocked (Archive Corrupt Logbook First)" if save_blocked else "[S]  Save Harbour Logbook Now")
	if _backup_btn != null:
		_backup_btn.disabled = no_save or save_blocked
		_backup_btn.text = "[B]  Snapshots Disabled (--no-save)" if no_save else ("[B]  Snapshots Blocked (Archive Corrupt Logbook First)" if save_blocked else "[B]  Create Timestamped Backup Snapshot")

	if save_blocked:
		_subtitle_lbl.text = "⚠ LOGBOOK CORRUPT IN SLOT %d · SAVING PAUSED (Original file untouched on disk)" % active_slot
		_subtitle_lbl.add_theme_color_override("font_color", Color("#ff6f61"))
	elif no_save:
		_subtitle_lbl.text = "DISPOSABLE SESSION (--no-save) · Disk writes & slot changes disabled"
		_subtitle_lbl.add_theme_color_override("font_color", Palette.AMBER_GLOW)
	else:
		var age_txt := "Saved just now" if last_saved_age_s <= 3 else ("Saved %ds ago" % last_saved_age_s if last_saved_age_s < 3600 else "Unsaved fresh session")
		_subtitle_lbl.text = "Active Logbook: Slot %d  ·  %s" % [active_slot, age_txt]
		_subtitle_lbl.add_theme_color_override("font_color", Palette.VERDIGRIS)

	for i in _slot_cards.size():
		var sc: Dictionary = _slot_cards[i]
		var s_num := int(sc["slot"])
		var info: Dictionary = slot_summaries[i] if i < slot_summaries.size() else {"slot": s_num, "status": "missing"}
		var st := str(info.get("status", "missing"))
		var is_act := (s_num == active_slot) and not no_save
		var tag_act := "  [ACTIVE]" if is_act else ""
		var def_tag := " (Default)" if s_num == 1 else ""
		var stitle := sc["title"] as Label
		var smeta := sc["meta"] as Label
		var load_b := sc["load_btn"] as Button
		var new_b := sc["new_btn"] as Button
		load_b.disabled = no_save
		new_b.disabled = no_save
		stitle.text = "SLOT %d%s%s" % [s_num, def_tag, tag_act]
		stitle.add_theme_color_override("font_color", Palette.LANTERN if is_act else Palette.BRASS_BRIGHT)
		if st == "ok":
			var t_raw := str(info.get("tier", "derelict_cove"))
			var t_lbl := str(tier_names.get(t_raw, t_raw.capitalize().replace("_", " ")))
			var lm_bit := " · Lanternmouth Charted" if bool(info.get("lanternmouth_discovered", false)) else ""
			var mins := int(round(float(info.get("clock", 0.0)) / 60.0))
			smeta.text = "%s  ·  %d scrip  ·  %d Crew  ·  %d Built  ·  Shift %d (%dm)%s" % [
				t_lbl, int(info.get("scrip", 0)), int(info.get("residents", 0)),
				int(info.get("pieces", 0)), int(info.get("shift", 0)), mins, lm_bit,
			]
			smeta.add_theme_color_override("font_color", Palette.PARCHMENT)
			load_b.text = "[%d] Current Active Slot" % s_num if is_act else "[%d] Switch to Slot %d" % [s_num, s_num]
			load_b.add_theme_stylebox_override("normal", _plate_active if is_act else _plate_normal)
		elif st == "rejected":
			smeta.text = "⚠ CORRUPT / UNREADABLE JSON — Preserved untouched on disk"
			smeta.add_theme_color_override("font_color", Color("#ff7566"))
			load_b.text = ("[%d] Active Corrupt Slot — Press [R] to Recover" % s_num) if is_act else ("[%d] Switch to Slot %d (Corrupt)" % [s_num, s_num])
			load_b.add_theme_stylebox_override("normal", _plate_danger)
		elif is_act:
			smeta.text = "Active Unsaved Harbour Session — Press [S] to save to disk"
			smeta.add_theme_color_override("font_color", Palette.VERDIGRIS)
			load_b.text = "[%d] Current Active Slot (Unsaved)" % s_num
			load_b.add_theme_stylebox_override("normal", _plate_active)
		else:
			smeta.text = "Empty Logbook — Ready for a new harbour career"
			smeta.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
			load_b.text = "[%d] Start in Slot %d" % [s_num, s_num]
			load_b.add_theme_stylebox_override("normal", _plate_normal)

	var has_b := not backups.is_empty()
	_no_backups_lbl.visible = not has_b
	for bi in _backup_rows.size():
		var br: Dictionary = _backup_rows[bi]
		var brow := br["row"] as HBoxContainer
		var rbtn := br["btn"] as Button
		rbtn.disabled = no_save
		if bi >= backups.size():
			brow.visible = false
			br["path"] = ""
			continue
		var binfo: Dictionary = backups[bi]
		brow.visible = true
		br["path"] = str(binfo.get("path", ""))
		(br["label"] as Label).text = _format_backup_summary(binfo, tier_names)
	_refresh_armed_buttons()

func _lbl(parent: Control, txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l

func _make_btn(txt: String, normal_style: StyleBoxFlat) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_color_override("font_color", Palette.PARCHMENT)
	b.add_theme_color_override("font_hover_color", Palette.BRASS_BRIGHT)
	b.add_theme_stylebox_override("normal", normal_style)
	b.add_theme_stylebox_override("hover", _plate_hover)
	b.add_theme_stylebox_override("pressed", _plate_warn)
	return b
