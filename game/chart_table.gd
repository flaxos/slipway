extends PanelContainer
## Interactive Archipelago Chart Table: live map, click-to-pin waypoints,
## weather/tide forecasts, single-location fleet ledger, and Nell crew dispatch.

signal action_requested(key_code: int)
signal pin_requested(port_id: String)

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")
const Career = preload("res://game/career.gd")
const Charter = preload("res://game/charter.gd")
const Region = preload("res://game/region.gd")
const Service = preload("res://game/grotto_service.gd")
const Kiln = preload("res://game/kiln_recovery.gd")
const FleetDispatch = preload("res://game/fleet_dispatch.gd")
const Outpost = preload("res://game/outpost_charter.gd")
const CrownBases = preload("res://game/crown_bases.gd")
const Biomes = preload("res://game/biomes.gd")
const Lifelines = preload("res://game/lifelines.gd")

const PORTS := [
	{"id": "jacks", "name": "Barnacle Jack’s", "pos": Career.HOME, "kind": "home", "label_off": Vector2(-94, 14)},
	{"id": "wrens", "name": "Wren’s Grotto", "pos": Career.GROTTO, "kind": "hub", "label_off": Vector2(10, -8)},
	{"id": "crown", "name": "Crown Relay", "pos": Career.CROWN, "kind": "spire", "label_off": Vector2(10, -2)},
	{"id": "kettle", "name": "Boiling Kettle", "pos": Career.BLINK, "kind": "salvage", "label_off": Vector2(-92, 16)},
	{"id": "needlehaven", "name": "Needlehaven", "pos": Region.NEEDLEHAVEN, "kind": "slip", "label_off": Vector2(-86, -8)},
	{"id": "lampwick", "name": "Lampwick Inlet", "pos": Charter.HARBOR, "kind": "port", "label_off": Vector2(-98, -6)},
	{"id": "bellwater", "name": "Bellwater Basin", "pos": Region.BELLWATER, "kind": "port", "label_off": Vector2(12, 4)},
	{"id": "far_lantern", "name": "Far Lantern", "pos": Region.RAFT_DESK, "kind": "raft", "label_off": Vector2(-34, 20)},
	{"id": "kiln_bay", "name": "Kiln Bay", "pos": Region.KILN_SLIP, "kind": "volcano", "label_off": Vector2(-12, 16)},
	{"id": "port_orlov", "name": "Port Orlov", "pos": Region.ORLOV_SLIP, "kind": "citadel", "label_off": Vector2(-28, 22)},
]

var canvas: _ChartCanvas
var title_label: Label
var weather_label: Label
var intel_label: Label
var fleet_label: Label
var base_label: Label
var dispatch_status: Label
var dispatch_buttons: Array[Button] = []
var wingman_btn: Button
var wayfarer_btn: Button
var sos_btn: Button
var raid_btn: Button
var boss_btn: Button
var pin_btn: Button

var _btn_normal: StyleBoxFlat
var _btn_hover: StyleBoxFlat
var _btn_disabled: StyleBoxFlat

static func port_spec(id: String) -> Dictionary:
	for p in PORTS:
		if p["id"] == id:
			return p
	return {}

static func _lifeline_markers(career) -> Array:
	var out: Array = []
	for s in Lifelines.SITES:
		var anchor_pos: Vector3 = s["b"]["pos"] if str(s["mode"]) == "connect" else s["a"]["pos"]
		out.append({"pos": anchor_pos, "name": str(s["island"]), "restored": career.lifelines.is_restored(str(s["id"]))})
	return out

func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -480
	offset_right = 480
	offset_top = -224
	offset_bottom = 266

	add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 20, 16, true))

	_btn_normal = UiCraft.make_plate_style(Color(Palette.IRON_PANEL, 0.95), Palette.BRASS_DIM, 9, 4, false, false)
	_btn_hover = UiCraft.make_plate_style(Color(Palette.WALNUT, 0.99), Palette.BRASS_BRIGHT, 9, 4, false, false)
	_btn_disabled = UiCraft.make_recessed_style(9, 4, Color(Palette.BRASS_DIM, 0.35))

	var root_col := VBoxContainer.new()
	root_col.add_theme_constant_override("separation", 10)
	add_child(root_col)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	root_col.add_child(header)

	title_label = _make_label(header, 17, Palette.BRASS_BRIGHT, false)
	title_label.text = "GRAND ARCHIPELAGO CHART"
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	weather_label = _make_label(header, 12, Color("#b9d8cb"), false)
	weather_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	pin_btn = _make_pill("0 · Clear Pin", KEY_0)
	pin_btn.visible = false
	header.add_child(pin_btn)

	wingman_btn = _make_pill("U · Wingman", KEY_U)
	wingman_btn.visible = false
	header.add_child(wingman_btn)

	wayfarer_btn = _make_pill("5 · Move Wayfarer", KEY_5)
	wayfarer_btn.visible = false
	header.add_child(wayfarer_btn)

	sos_btn = _make_pill("6 · SOS Flare", KEY_6)
	sos_btn.visible = false
	header.add_child(sos_btn)

	raid_btn = _make_pill("7 · Rig Raid", KEY_7)
	raid_btn.visible = false
	header.add_child(raid_btn)

	boss_btn = _make_pill("8 · Ironhook", KEY_8)
	boss_btn.visible = true
	header.add_child(boss_btn)

	var close_btn := _make_pill("M / Esc", KEY_ESCAPE)
	header.add_child(close_btn)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_col.add_child(body)

	# Left: interactive nautical chart canvas
	var map_frame := PanelContainer.new()
	map_frame.custom_minimum_size = Vector2(582, 384)
	map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_frame.add_theme_stylebox_override("panel", _style(Color("#10171f", 1.0), Palette.BRASS, 2, 2, 4, 4))
	body.add_child(map_frame)

	canvas = _ChartCanvas.new()
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.port_clicked.connect(func(pid: String) -> void: pin_requested.emit(pid))
	map_frame.add_child(canvas)

	# Right: live intel, fleet ledger & Nell crew dispatch
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(324, 0)
	side.add_theme_constant_override("separation", 6)
	body.add_child(side)

	var intel_box := _section_box(side, "FORECASTS & WINDOWS")
	intel_label = _make_label(intel_box, 12, Color("#cfe3d9"))
	intel_label.custom_minimum_size.x = 298

	var fleet_box := _section_box(side, "FLEET LEDGER · ONE BERTH EACH")
	fleet_label = _make_label(fleet_box, 11, Color("#cfe3d9"))
	fleet_label.custom_minimum_size.x = 298
	base_label = _make_label(fleet_box, 11, Palette.LANTERN)
	base_label.custom_minimum_size.x = 298

	var disp_box := _section_box(side, "CREW DISPATCH · NELL & TOMAS")
	dispatch_status = _make_label(disp_box, 12, Color("#b8d7ca"))
	dispatch_status.custom_minimum_size.x = 298
	for i in FleetDispatch.ROUTES.size():
		var route: Dictionary = FleetDispatch.ROUTES[i]
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size.x = 298
		btn.add_theme_font_size_override("font_size", 11)
		var code: int = int(route["key"])
		btn.pressed.connect(func() -> void: action_requested.emit(code))
		disp_box.add_child(btn)
		dispatch_buttons.append(btn)

	var foot := _make_label(root_col, 12, Color("#95bbb0"), false)
	foot.text = "Click port/Carrier/Ironhook to pin · 1–4 Dispatch · 5 Wayfarer · 6 SOS · 7 Raid · 8 Ironhook · U Wingman"
	hide()

func _style(bg: Color, border: Color, width: int, radius: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s

func _section_box(parent: Control, heading_text: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiCraft.make_recessed_style(9, 6, Palette.BRASS_DIM))
	parent.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	panel.add_child(col)
	var lbl := _make_label(col, 11, Palette.BRASS_BRIGHT)
	lbl.text = heading_text
	return col

func _make_label(parent: Control, sz: int, col: Color, wrap := true) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l

func _make_pill(caption: String, key_code: int) -> Button:
	var b := Button.new()
	b.text = caption
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", Palette.SAIL)
	b.add_theme_color_override("font_hover_color", Palette.LANTERN)
	b.add_theme_stylebox_override("normal", _btn_normal)
	b.add_theme_stylebox_override("hover", _btn_hover)
	b.add_theme_stylebox_override("pressed", _btn_hover)
	b.pressed.connect(func() -> void: action_requested.emit(key_code))
	return b

func sync_chart(career: Career, sim_pos: Vector3, sim_yaw: float, weather_report: String, active_target: Vector3, pin_id: String, wingman_active := false, wingman_mode := "", wingman_pos := Vector3.ZERO, corsair_active := false, corsair_pos := Vector3.ZERO, barges: Array = []) -> void:
	weather_label.text = "%s   ·   %d scrip" % [weather_report, career.balance()]
	pin_btn.visible = not pin_id.is_empty()
	wingman_btn.visible = career.service.staffed() and not career.fleet.active() and not career.service.transferring()
	if wingman_btn.visible:
		wingman_btn.text = ("U · Wingman: " + wingman_mode) if wingman_active else "U · Wingman"
	var outp = career.outpost
	wayfarer_btn.visible = outp.owned
	if wayfarer_btn.visible:
		wayfarer_btn.text = "5 · Wayfarer %ds" % ceili(outp.transit_remaining(career.clock)) if outp.in_transit(career.clock) else "5 · Move Wayfarer"
	sos_btn.visible = career.service.staffed()
	if sos_btn.visible:
		sos_btn.text = "6 · SOS Active" if outp.sos_active() else "6 · Answer SOS"
	raid_btn.visible = not career.rigging.nodes.is_empty()
	if raid_btn.visible:
		raid_btn.text = "7 · Raid Active!" if career.economy.raid_active else "7 · Rig Raid"
	boss_btn.visible = career.service.staffed() or career.fortress.boss_alive
	if boss_btn.visible:
		boss_btn.text = "8 · Ironhook" if career.fortress.boss_alive else "8 · Hunt Ironhook"

	var has_seismic: bool = career.fleet.has_base(FleetDispatch.SEISMIC)
	var has_mirror: bool = career.lifelines.has_signal_mirror()
	var breach_unlocked: bool = (career.leg == Career.Leg.COMPLETE and career.service.staffed()) or has_mirror
	var tide_txt := "EXPOSED (%ds)" % ceili(career.window_seconds()) if career.window_open() else "Opens in %ds" % ceili(career.window_seconds())
	var shoulder_txt := "OPEN" if Kiln.south_open(career.clock) else "CLOSED"
	var breach_txt := "Quiet"
	var breach_visible := false
	var breach_warn := false
	var breach_pos := Vector3.ZERO
	var breach_name := ""
	if breach_unlocked:
		var site: Dictionary = career.breach.current_site(career.clock)
		if career.breach.is_active(career.clock):
			breach_visible = true
			breach_pos = site["pos"]
			breach_name = str(site["name"])
			breach_txt = "BREACH %s (%ds)" % [breach_name, ceili(career.breach.active_remaining(career.clock))]
		elif (has_seismic or has_mirror) and career.breach.is_warning(career.clock):
			breach_visible = true
			breach_warn = true
			breach_pos = site["pos"]
			breach_name = str(site["name"])
			breach_txt = "TREMOR %s (%ds)" % [breach_name, ceili(career.breach.warn_remaining(career.clock))]
	var seis_tag := " [MIRROR]" if has_mirror else (" [SEISMIC]" if has_seismic else "")
	var reg = career.regatta
	var bases = career.bases
	var exp_txt := " · Postcards %d/6" % reg.postcards.size() if (reg.postcards.size() > 0 or reg.gannet_owned or reg.races_finished > 0) else ""
	var mesa_txt := " · Mesas %d/12 · Caves %d/3" % [bases.total_built_tiers(), bases.charted_caves.size()] if (bases.total_built_tiers() > 0 or bases.charted_caves.size() > 0) else ""
	var mirror_txt := " · Relics %d/3 · Vitality %d/3" % [career.salvage_hoist.recovered_count(), career.lifelines.vitality_stage()] if has_mirror else ""
	var glider_txt := " · Gliders %d/3" % career.tow_glider.completed.size() if (career.tow_glider.is_active() or career.tow_glider.completed.size() > 0) else ""
	var life_txt := "\nLifelines restored %d/%d · Cable aboard %d spool%s%s%s" % [career.lifelines.restored_count(), Lifelines.SITES.size(), career.lifelines.spools, "" if career.lifelines.spools == 1 else "s", mirror_txt, glider_txt]
	intel_label.text = "Kettle Tide%s: %s  ·  Shoulder: %s\nBlink-Island: %s%s%s%s" % [seis_tag, tide_txt, shoulder_txt, breach_txt, exp_txt, mesa_txt, life_txt]

	# Single-location fleet ledger (Albatross, Moth, optional Sovereign-6 & Gannet Mk.II, Cormorant)
	var svc = career.service
	var flt = career.fleet
	var clip = career.clipper
	var other_craft_active: bool = clip.sovereign_active or reg.gannet_active
	var alb_loc := "Piloted by you" if (svc.active == Service.ALBATROSS and not other_craft_active) else "Not yet acquired"
	var moth_loc := "Piloted by you" if (svc.active == Service.MOTH and not other_craft_active) else "Locked (Night Watch)"
	if other_craft_active:
		var disp_loc := "Deep Lagoon Buoy" if clip.sovereign_active else "Jack’s Slip"
		if clip.tomas_active() and clip.tomas_craft == svc.active:
			var tr := FleetDispatch.route_spec(clip.tomas_route)
			disp_loc = "Tomas · %s (%ds)" % [str(tr.get("dest_name", "")), ceili(clip.tomas_remaining(career.clock))]
		if svc.active == Service.ALBATROSS:
			alb_loc = disp_loc
		elif svc.active == Service.MOTH:
			moth_loc = disp_loc
	if svc.staffed():
		var parked_id: String = str(svc.parked.get("id", ""))
		var loc := svc.berth_name(str(svc.parked.get("berth", "")))
		if flt.active():
			var rspec := FleetDispatch.route_spec(flt.active_route)
			loc = "Nell · %s (%ds)" % [str(rspec.get("dest_name", "")), ceili(flt.remaining(career.clock))]
		elif wingman_active:
			loc = "Nell · 3D Wingman (%s)" % wingman_mode
		if parked_id == Service.ALBATROSS:
			alb_loc = loc
		elif parked_id == Service.MOTH:
			moth_loc = loc
	var corm_loc := "Moored at Crown Relay"
	if career.passage.owned:
		corm_loc = "Underway" if not career.passage.moored() else ("Moored at " + career.passage.port_name(career.passage.berth))
	var flines := ["Albatross: %s" % alb_loc, "Moth: %s" % moth_loc]
	if clip.sovereign_owned and reg.gannet_owned:
		var sov_s := "Piloted" if clip.sovereign_active else ("Tomas" if (clip.tomas_active() and clip.tomas_craft == clip.SOVEREIGN_ID) else "Buoy")
		var gan_s := "Piloted" if reg.gannet_active else "Jack’s Slip"
		flines.append("Sovereign-6: %s · Gannet Mk.II: %s" % [sov_s, gan_s])
	elif clip.sovereign_owned:
		var sov_loc := "Piloted by you" if clip.sovereign_active else "Deep Lagoon Buoy"
		if clip.tomas_active() and clip.tomas_craft == clip.SOVEREIGN_ID:
			var trs := FleetDispatch.route_spec(clip.tomas_route)
			sov_loc = "Tomas · %s (%ds)" % [str(trs.get("dest_name", "")), ceili(clip.tomas_remaining(career.clock))]
		flines.append("Sovereign-6: %s" % sov_loc)
	elif reg.gannet_owned:
		flines.append("Gannet Mk.II: %s" % ("Piloted by you" if reg.gannet_active else "Jack’s Racing Slip"))
	flines.append("Cormorant: %s" % corm_loc)
	fleet_label.text = "\n".join(flines)

	var btags: Array[String] = []
	if flt.has_base(FleetDispatch.GEOTHERMAL):
		btags.append("Geothermal")
	if flt.has_base(FleetDispatch.RAILWAY):
		btags.append("Railway")
	if has_seismic:
		btags.append("Seismic")
	if outp.owned:
		btags.append("Wayfarer+Derrick" if outp.derrick_built else "Wayfarer")
	base_label.text = "Base: " + (" · ".join(btags) if not btags.is_empty() else "Stock (upgrade via Tab)")

	# Crew Dispatch panel (Nell primary, or Tomas independent slot when hired & spare boat free!)
	var kiln_ready: bool = career.kiln.working(career.clock)
	var nell_free: bool = svc.staffed() and not flt.active() and not svc.transferring() and not wingman_active and not svc.parked.is_empty()
	var tomas_craft: String = clip.free_craft_for_tomas(svc, flt, wingman_active) if (clip.tomas_hired and not clip.tomas_active()) else ""
	var use_tomas: bool = (not nell_free) and not tomas_craft.is_empty()
	var status_parts: Array[String] = []
	if flt.active():
		var rspec := FleetDispatch.route_spec(flt.active_route)
		status_parts.append("Nell (%s → %s · %ds · +%d)" % [
			svc.craft_name(flt.craft_id), str(rspec.get("dest_name", "")), ceili(flt.remaining(career.clock)), flt.pending_pay])
	elif wingman_active:
		status_parts.append("Nell flying wingman (%s)" % wingman_mode)
	if clip.tomas_active():
		var tr2 := FleetDispatch.route_spec(clip.tomas_route)
		status_parts.append("Tomas (%s → %s · %ds · +%d)" % [
			clip.craft_display_name(clip.tomas_craft), str(tr2.get("dest_name", "")), ceili(clip.tomas_remaining(career.clock)), clip.tomas_pay])
	if use_tomas:
		var bonus_t := " (+30% Sovereign!)" if tomas_craft == clip.SOVEREIGN_ID else ""
		dispatch_status.text = (" · ".join(status_parts) + "\n" if not status_parts.is_empty() else "") + "Ready: Assign Tomas in %s%s" % [clip.craft_display_name(tomas_craft), bonus_t]
	elif not status_parts.is_empty() and not nell_free:
		dispatch_status.text = " · ".join(status_parts)
	elif not svc.staffed():
		dispatch_status.text = "Bring Iona home (Night Watch at Wren’s) to unlock autonomous crew dispatches."
	elif svc.transferring():
		dispatch_status.text = "Nell is ferrying %s between harbours (%ds)." % [svc.craft_name(str(svc.parked.get("id", ""))), ceili(svc.transfer_remaining(career.clock))]
	else:
		var bonus_note := " (+25% Seismic bonus!)" if has_seismic else ""
		dispatch_status.text = ("Tomas active · " if clip.tomas_active() else "") + "Ready: Assign Nell in %s (%s)%s" % [svc.craft_name(str(svc.parked.get("id", ""))), svc.berth_name(str(svc.parked.get("berth", ""))), bonus_note]

	for i in FleetDispatch.ROUTES.size():
		var route: Dictionary = FleetDispatch.ROUTES[i]
		var rid: String = route["id"]
		var btn := dispatch_buttons[i]
		var ok := false
		var pay := 0
		if use_tomas:
			var tgate: Dictionary = clip.can_tomas_dispatch(rid, svc, flt, wingman_active, kiln_ready, career.orlov.visited)
			ok = bool(tgate["ok"])
			pay = clip.tomas_route_payout(rid, tomas_craft, has_seismic)
		else:
			var gate: Dictionary = flt.can_dispatch(rid, svc, kiln_ready, career.orlov.visited)
			ok = bool(gate["ok"]) and not wingman_active
			pay = flt.route_payout(rid)
		var lock_note := " (visit NW)" if (bool(route.get("needs_orlov", false)) and not career.orlov.visited) else ""
		var crew_tag := " [Tomas]" if use_tomas else ""
		var dur_s := roundi(float(route["duration"]) * outp.dispatch_speed_scale())
		btn.text = "%d  %s · +%d · %ds%s%s" % [i + 1, str(route["name"]), pay, dur_s, lock_note, crew_tag]
		btn.disabled = not ok
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if ok else Control.CURSOR_ARROW
		btn.add_theme_stylebox_override("normal", _btn_normal if ok else _btn_disabled)
		btn.add_theme_stylebox_override("hover", _btn_hover if ok else _btn_disabled)
		btn.add_theme_stylebox_override("pressed", _btn_hover if ok else _btn_disabled)
		btn.add_theme_stylebox_override("disabled", _btn_disabled)
		btn.add_theme_color_override("font_color", Palette.SAIL)
		btn.add_theme_color_override("font_hover_color", Palette.LANTERN)
		btn.add_theme_color_override("font_disabled_color", Color("#7d9c94"))

	# Feed live positions to the vector map canvas
	var dispatch_origin := Vector3.ZERO
	var dispatch_dest := Vector3.ZERO
	var dispatch_pos := Vector3.ZERO
	if flt.active():
		dispatch_origin = svc.berth_position(flt.origin_berth)
		if dispatch_origin == Vector3.ZERO:
			dispatch_origin = Service.STAFF_SLIP
		dispatch_dest = FleetDispatch.route_spec(flt.active_route).get("dest", Service.STAFF_SLIP)
		dispatch_pos = flt.world_position(career.clock, svc)
	var parked_pos := Vector3.ZERO
	var parked_name := ""
	if svc.staffed() and not flt.active() and not svc.transferring() and not wingman_active:
		parked_pos = svc.berth_position(str(svc.parked.get("berth", "")))
		parked_name = svc.craft_name(str(svc.parked.get("id", "")))
	var mesa_markers: Array = []
	for ms in CrownBases.SITES:
		var msid: String = str(ms["id"])
		mesa_markers.append({
			"id": msid,
			"name": str(ms["name"]),
			"pos": ms["pos"],
			"tiers": bases.site_tier_count(msid),
		})
	canvas.set_state({
		"player_pos": sim_pos,
		"player_yaw": sim_yaw,
		"target_pos": active_target,
		"pin_id": pin_id,
		"kettle_open": career.window_open(),
		"shoulder_open": Kiln.south_open(career.clock),
		"ferry_home": career.kiln.working(career.clock) and career.night_shift.ferry_home(career.clock),
		"ferry_holding": career.kiln.working(career.clock) and not career.night_shift.ferry_called(),
		"cormorant_pos": career.passage.pos if career.passage.owned else Vector3.ZERO,
		"parked_pos": parked_pos,
		"parked_name": parked_name,
		"dispatch_active": flt.active(),
		"dispatch_origin": dispatch_origin,
		"dispatch_dest": dispatch_dest,
		"dispatch_pos": dispatch_pos,
		"tomas_active": clip.tomas_active(),
		"tomas_origin": Region.LAGOON_BUOY,
		"tomas_dest": FleetDispatch.route_spec(clip.tomas_route).get("dest", Region.LAGOON_BUOY) if clip.tomas_active() else Vector3.ZERO,
		"tomas_pos": clip.tomas_world_position(career.clock) if clip.tomas_active() else Vector3.ZERO,
		"wingman_active": wingman_active,
		"wingman_pos": wingman_pos,
		"breach_visible": breach_visible,
		"breach_warn": breach_warn,
		"breach_pos": breach_pos,
		"breach_name": breach_name,
		"corsair_active": corsair_active,
		"corsair_pos": corsair_pos,
		"base_count": flt.owned_bases.size(),
		"wayfarer_owned": outp.owned,
		"wayfarer_pos": outp.world_pos(career.clock) if outp.owned else Vector3.ZERO,
		"wayfarer_transit": outp.in_transit(career.clock),
		"wayfarer_from": Outpost.anchor_pos(outp.from_anchor) if outp.in_transit(career.clock) else Vector3.ZERO,
		"wayfarer_dest": Outpost.anchor_pos(outp.anchor_id) if outp.owned else Vector3.ZERO,
		"wayfarer_anchor": Outpost.anchor_name(outp.anchor_id),
		"convoy_pos": Outpost.convoy_pose(career.clock)["pos"],
		"convoy_mail": outp.mail_available(career.clock),
		"leviathan_pos": career.leviathan.pos,
		"pirate_actors": career.combat.actors,
		"raid_active": career.economy.raid_active,
		"raid_pos": career.economy.active_raid_pos,
		"boss_alive": career.fortress.boss_alive,
		"lifeline_sites": _lifeline_markers(career),
		"ferry_barges": barges,
		"salvage_relics": career.salvage_hoist.active_sites(),
		"glider_active": career.tow_glider.is_active(),
		"glider_pos": career.tow_glider.pos,
		"glider_target": career.tow_glider.active_spec().get("target", Vector3.ZERO),
		"glider_name": str(career.tow_glider.active_spec().get("name", "")),
		"boss_pos": career.fortress.boss_pos,
		"boss_hp": career.fortress.boss_hp_fraction(),
		"sos_active": outp.sos_stage == Outpost.SosStage.SIGNAL,
		"sos_pos": outp.current_sos_site()["pos"] if outp.sos_stage == Outpost.SosStage.SIGNAL else Vector3.ZERO,
		"sos_name": str(outp.current_sos_site()["name"]) if outp.sos_stage == Outpost.SosStage.SIGNAL else "",
		"mesa_sites": mesa_markers,
	})

class _ChartCanvas extends Control:
	signal port_clicked(port_id: String)

	const PaletteRef = preload("res://game/palette.gd")
	const ChartRef = preload("res://game/chart_table.gd")

	var state: Dictionary = {}
	var _hovered_id := ""

	func set_state(next_state: Dictionary) -> void:
		state = next_state
		queue_redraw()

	func world_to_map(pos: Vector3) -> Vector2:
		var w := size.x
		var h := size.y
		var cx := w * 0.50
		var cy := h * 0.56
		var dx := pos.x
		var dz := pos.z - (-650.0)
		var sx := cx + signf(dx) * pow(clampf(absf(dx) / 3600.0, 0.0, 1.15), 0.64) * (w * 0.44)
		var sy := cy + signf(dz) * pow(clampf(absf(dz) / 4200.0, 0.0, 1.15), 0.62) * (h * 0.45)
		return Vector2(clampf(sx, 26.0, w - 26.0), clampf(sy, 22.0, h - 22.0))

	func port_at_point(pt: Vector2) -> String:
		if bool(state.get("sos_active", false)):
			var sp := world_to_map(state["sos_pos"])
			if sp.distance_to(pt) < 26.0:
				return "sos_flare"
		if bool(state.get("wayfarer_owned", false)):
			var wp := world_to_map(state["wayfarer_pos"])
			if wp.distance_to(pt) < 24.0:
				return "wayfarer"
		if bool(state.get("boss_alive", false)):
			var ibp := world_to_map(state["boss_pos"])
			if ibp.distance_to(pt) < 26.0:
				return "ironhook"
		var lev_pos: Vector3 = state.get("leviathan_pos", Vector3.ZERO)
		if lev_pos != Vector3.ZERO and world_to_map(lev_pos).distance_to(pt) < 26.0:
			return "leviathan"
		var cv_pos: Vector3 = state.get("convoy_pos", Vector3.ZERO)
		if cv_pos != Vector3.ZERO and world_to_map(cv_pos).distance_to(pt) < 22.0:
			return "convoy"
		if bool(state.get("breach_visible", false)):
			var bp := world_to_map(state["breach_pos"])
			if bp.distance_to(pt) < 26.0:
				return "blink_breach"
		var best := ""
		var best_d := 26.0
		for spec in ChartRef.PORTS:
			var p := world_to_map(spec["pos"])
			var d := p.distance_to(pt)
			if d < best_d:
				best_d = d
				best = str(spec["id"])
		if best.is_empty():
			for lm in ChartRef.Biomes.GRAND_LANDMARKS:
				var lp := world_to_map(lm["pos"])
				if lp.distance_to(pt) < 26.0:
					return "grand:" + str(lm["id"])
			for ms in state.get("mesa_sites", []):
				var mp := world_to_map(ms["pos"]) + Vector2(-10, -10)
				if mp.distance_to(pt) < 20.0:
					return "mesa:" + str(ms["id"])
		return best

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var hit := port_at_point(event.position)
			if hit != _hovered_id:
				_hovered_id = hit
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not hit.is_empty() else Control.CURSOR_ARROW
				queue_redraw()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var hit := port_at_point(event.position)
			if not hit.is_empty():
				port_clicked.emit(hit)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var font := ThemeDB.fallback_font
		# Grand 4-Biome Brass & Maritime Nautical Chart canvas
		draw_rect(Rect2(Vector2.ZERO, size), Color("#111b24"), true)
		# Shaded Regional Biome Zones across the 4 grand quadrants
		draw_rect(Rect2(0, 0, w, h * 0.28), Color("#1c3252", 0.44), true)             # North: Cloud-Deck Citadel
		draw_rect(Rect2(0, h * 0.28, w * 0.27, h * 0.72), Color("#4a251c", 0.32), true)  # West: Red-Arch Pirate Reef
		draw_rect(Rect2(w * 0.73, h * 0.28, w * 0.27, h * 0.72), Color("#4a3a1e", 0.34), true) # East: Caldera Hot Springs
		draw_rect(Rect2(w * 0.27, h * 0.28, w * 0.46, h * 0.72), Color("#154042", 0.32), true) # Center: Sunbreak Shoals
		var grid_col := Color(PaletteRef.BRASS_DIM, 0.28)
		for gx in range(1, 6):
			var x := w * float(gx) / 6.0
			draw_line(Vector2(x, 0), Vector2(x, h), grid_col, 1.0)
		for gy in range(1, 5):
			var y := h * float(gy) / 5.0
			draw_line(Vector2(0, y), Vector2(w, y), grid_col, 1.0)
		# Regional Cartography Watermarks
		draw_string(font, Vector2(w * 0.36, 16.0), "CLOUD-DECK CITADEL · HIGH CROWN", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#a6c8e8", 0.78))
		draw_string(font, Vector2(10.0, h * 0.36), "RED-ARCH", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#e89a72", 0.78))
		draw_string(font, Vector2(10.0, h * 0.36 + 12.0), "PIRATE REEF", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#e89a72", 0.65))
		draw_string(font, Vector2(w - 118.0, h * 0.36), "CALDERA HOT", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#f2c878", 0.78))
		draw_string(font, Vector2(w - 118.0, h * 0.36 + 12.0), "SPRINGS & HUBS", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#6de8d8", 0.72))
		draw_string(font, Vector2(w * 0.38, h - 10.0), "SUNBREAK SHOALS · SAFE HAVEN", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#7de0c4", 0.72))
		# Decorative brass nautical compass rose in lower-left corner
		var rose := Vector2(46.0, h - 46.0)
		draw_arc(rose, 22.0, 0.0, TAU, 28, Color(PaletteRef.BRASS, 0.62), 1.4)
		draw_line(rose + Vector2(0, -26), rose + Vector2(0, 26), Color(PaletteRef.BRASS_BRIGHT, 0.68), 1.2)
		draw_line(rose + Vector2(-24, 0), rose + Vector2(24, 0), Color(PaletteRef.BRASS, 0.52), 1.0)
		draw_string(font, rose + Vector2(-4, -29), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, PaletteRef.BRASS_BRIGHT)

		if state.is_empty():
			return

		# Subtle sea lanes linking Wren's to outer regions
		var wrens_pt := world_to_map(Career.GROTTO)
		var lane_col := Color("#4c827b", 0.32)
		for target_pos in [Career.HOME, Charter.HARBOR, Region.BELLWATER, Region.RAFT_DESK, Region.KILN_SLIP, Region.ORLOV_SLIP]:
			draw_dashed_line(wrens_pt, world_to_map(target_pos), lane_col, 1.2, 6.0)

		# Active Nell crew dispatch arc & moving boat
		if bool(state.get("dispatch_active", false)):
			var p0 := world_to_map(state["dispatch_origin"])
			var p1 := world_to_map(state["dispatch_dest"])
			var cur := world_to_map(state["dispatch_pos"])
			draw_dashed_line(p0, p1, Color("#8ee6bc", 0.78), 2.0, 5.0)
			draw_circle(cur, 5.5, Color("#8ee6bc"))
			draw_arc(cur, 9.0, 0.0, TAU, 16, Color("#8ee6bc", 0.55), 1.4)
			draw_string(font, cur + Vector2(9, -6), "NELL", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#b9f5d7"))
		elif bool(state.get("wingman_active", false)):
			var wp := world_to_map(state["wingman_pos"]) + Vector2(12, 8)
			draw_circle(wp, 4.8, Color("#8ee6bc"))
			draw_arc(wp, 8.5, 0.0, TAU, 16, Color("#8ee6bc", 0.65), 1.5)
			draw_string(font, wp + Vector2(8, 3), "NELL (WING)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#b9f5d7"))

		# Independent Tomas crew dispatch arc & moving craft (runs even alongside Nell!)
		if bool(state.get("tomas_active", false)):
			var tp0 := world_to_map(state["tomas_origin"])
			var tp1 := world_to_map(state["tomas_dest"])
			var tcur := world_to_map(state["tomas_pos"])
			draw_dashed_line(tp0, tp1, Color("#f2c86b", 0.80), 2.0, 5.0)
			draw_circle(tcur, 5.5, Color("#f2c86b"))
			draw_arc(tcur, 9.0, 0.0, TAU, 16, Color("#f2c86b", 0.60), 1.4)
			draw_string(font, tcur + Vector2(9, 10), "TOMAS", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#ffe3a3"))

		# Active or incoming Blink-Island seismic breach marker (clickable!)
		if bool(state.get("breach_visible", false)):
			var bp := world_to_map(state["breach_pos"])
			var warn := bool(state.get("breach_warn", false))
			var col := Color("#ff8f5c") if warn else Color("#ffd278")
			draw_arc(bp, 17.0, 0.0, TAU, 24, Color(col, 0.55), 1.6)
			draw_arc(bp, 11.0, 0.0, TAU, 20, col, 2.2)
			draw_circle(bp, 5.0, col)
			var btag := ("TREMOR · " if warn else "BREACH · ") + str(state.get("breach_name", ""))
			draw_string(font, bp + Vector2(-48, -20), btag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col)

		# Active Red-Pennant Corsair patrol icon (only on opt-in Blockade Runs!)
		if bool(state.get("corsair_active", false)):
			var csp := world_to_map(state["corsair_pos"])
			var ccol := Color("#e85d50")
			draw_arc(csp, 10.5, 0.0, TAU, 16, Color(ccol, 0.72), 1.6)
			draw_circle(csp, 4.5, ccol)
			draw_string(font, csp + Vector2(10, -4), "CORSAIR · SERA", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#ffb2a6"))

		# Wayfarer Mobile Outpost Barge & live sea-transit track!
		if bool(state.get("wayfarer_owned", false)):
			var wpos := world_to_map(state["wayfarer_pos"])
			if bool(state.get("wayfarer_transit", false)):
				var wf := world_to_map(state["wayfarer_from"])
				var wd := world_to_map(state["wayfarer_dest"])
				draw_dashed_line(wf, wd, Color("#73d8c6", 0.85), 2.2, 6.0)
				draw_arc(wd, 8.5, 0.0, TAU, 14, Color("#73d8c6", 0.75), 1.6)
			draw_rect(Rect2(wpos - Vector2(6, 6), Vector2(12, 12)), Color("#4fb8a6"), true)
			draw_rect(Rect2(wpos - Vector2(6, 6), Vector2(12, 12)), PaletteRef.LANTERN, false, 1.8)
			var wtag := "WAYFARER" + (" (TRANSIT)" if bool(state.get("wayfarer_transit", false)) else "")
			draw_string(font, wpos + Vector2(10, 14), wtag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#a7f0e0"))

		# Active Pirate Raid on Player Rigging Network!
		if bool(state.get("raid_active", false)):
			var rpt := world_to_map(state["raid_pos"])
			var rcol := Color("#ff4c38")
			draw_arc(rpt, 17.0, 0.0, TAU, 20, Color(rcol, 0.65), 1.8)
			draw_arc(rpt, 11.0, 0.0, TAU, 16, rcol, 2.2)
			draw_string(font, rpt + Vector2(14, -8), "RIG RAID!", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#ff9885"))

		# Live outer-region Red-Pennant Pirate Fleet & Charter Convoy markers!
		for pa in state.get("pirate_actors", []):
			if not bool(pa.get("alive", false)):
				continue
			var pap := world_to_map(pa["pos"])
			var is_ch := str(pa.get("faction", "")) == "charter"
			var pcol := PaletteRef.BRASS_BRIGHT if is_ch else Color("#e85542")
			var r_dot := 5.5 if str(pa.get("kind", "")) in ["gunboat", "convoy"] else 3.2
			draw_circle(pap, r_dot, pcol)
			if str(pa.get("kind", "")) in ["gunboat", "convoy"]:
				draw_arc(pap, 9.5, 0.0, TAU, 14, Color(pcol, 0.72), 1.5)
				draw_string(font, pap + Vector2(10, 4), "CHARTER CONVOY" if is_ch else "RED BRIGAND", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, pcol)

		# Lifeline island communities: red STRANDED until reconnected, then warm gold.
		for ls in state.get("lifeline_sites", []):
			var lsp := world_to_map(ls["pos"]) + Vector2(0, -18)
			var done := bool(ls["restored"])
			var lcol2 := PaletteRef.LANTERN if done else Color("#ff5a3c")
			draw_arc(lsp, 6.5, 0.0, TAU, 16, lcol2, 1.8)
			if done:
				draw_circle(lsp, 3.4, lcol2)
			else:
				draw_line(lsp + Vector2(-3.0, -3.0), lsp + Vector2(3.0, 3.0), lcol2, 1.8)
				draw_line(lsp + Vector2(3.0, -3.0), lsp + Vector2(-3.0, 3.0), lcol2, 1.8)
			var tag := "LIVE" if done else "SOS"
			var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			var tag_pos := lsp + Vector2(-tw * 0.5, -10)
			draw_rect(Rect2(tag_pos + Vector2(-3, -8), Vector2(tw + 6, 10)), Color(PaletteRef.IRON_DARK, 0.88), true)
			draw_rect(Rect2(tag_pos + Vector2(-3, -8), Vector2(tw + 6, 10)), Color(lcol2, 0.72), false, 1.0)
			draw_string(font, tag_pos, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, lcol2)

		# Submerged/Hoisting/Surfaced Pre-Surge Salvage Relics (Phase L2 Balloon-Hoist Salvage)
		for sr in state.get("salvage_relics", []):
			var srp := world_to_map(sr["pos"])
			var sst := str(sr["state"])
			var scol := Color("#5ceee4") if sst == "submerged" else (PaletteRef.AMBER_GLOW if sst == "hoisting" else Color("#72ff9f"))
			draw_arc(srp, 6.2, 0.0, TAU, 12, scol, 1.8)
			draw_circle(srp, 2.2, scol)
			var stag := "RELIC" if sst == "submerged" else ("HOIST" if sst == "hoisting" else "READY")
			var stw := font.get_string_size(stag, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			var sp_pos := srp + Vector2(-stw * 0.5, 16)
			draw_rect(Rect2(sp_pos + Vector2(-2, -8), Vector2(stw + 4, 10)), Color(PaletteRef.IRON_DARK, 0.88), true)
			draw_rect(Rect2(sp_pos + Vector2(-2, -8), Vector2(stw + 4, 10)), Color(scol, 0.72), false, 1.0)
			draw_string(font, sp_pos, stag, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, scol)

		# Automated Inter-Island Ferry Barges running between restored Lifeline communities
		for bg in state.get("ferry_barges", []):
			var bgp := world_to_map(bg["pos"])
			var bd := PackedVector2Array([bgp + Vector2(0, -4.5), bgp + Vector2(4.5, 0), bgp + Vector2(0, 4.5), bgp + Vector2(-4.5, 0)])
			draw_colored_polygon(bd, PaletteRef.BRASS_BRIGHT)

		# Active Glider-Barge tow route & bullseye landing target (Phase L4)
		if bool(state.get("glider_active", false)):
			var gp := world_to_map(state["glider_pos"])
			var gt := world_to_map(state["glider_target"])
			draw_dashed_line(gp, gt, Color("#72ff9f", 0.85), 1.8, 5.0)
			draw_arc(gt, 8.5, 0.0, TAU, 16, Color("#72ff9f"), 2.0)
			draw_circle(gt, 3.0, Color("#fff2c2"))
			draw_string(font, gt + Vector2(10, 4), "GLIDER LZ", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#72ff9f"))

		# Colossal 195 m Pirate Sky-Dreadnought (The Ironhook) live boss marker!
		if bool(state.get("boss_alive", false)):
			var bpt := world_to_map(state["boss_pos"])
			var bcol := Color("#ff4733")
			var bdia := PackedVector2Array([bpt + Vector2(0, -8), bpt + Vector2(8, 0), bpt + Vector2(0, 8), bpt + Vector2(-8, 0)])
			draw_colored_polygon(bdia, bcol)
			draw_arc(bpt, 13.5, 0.0, TAU, 18, PaletteRef.BRASS_BRIGHT, 1.8)
			draw_string(font, bpt + Vector2(-52, -16), "IRONHOOK · 195m BOSS (%d%%)" % roundi(float(state.get("boss_hp", 1.0)) * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#ff9885"))

		# Colossal 310 m Carrier Airship (CSS Sovereign Dawn) live flagship marker!
		var lv_p: Vector3 = state.get("leviathan_pos", Vector3.ZERO)
		if lv_p != Vector3.ZERO:
			var lvp := world_to_map(lv_p)
			draw_rect(Rect2(lvp - Vector2(10, 5), Vector2(20, 4)), PaletteRef.BRASS_BRIGHT, true)
			draw_rect(Rect2(lvp - Vector2(10, -1), Vector2(20, 4)), PaletteRef.BRASS_BRIGHT, true)
			draw_rect(Rect2(lvp - Vector2(7, 2), Vector2(14, 4)), Color("#a63c2d"), true)
			draw_string(font, lvp + Vector2(13, 3), "SOVEREIGN DAWN (310m)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, PaletteRef.BRASS_BRIGHT)

		# CSS Ironwake Brass Charter Twin-Hull Dirigible (Crown Layer patrol)
		var cv_p: Vector3 = state.get("convoy_pos", Vector3.ZERO)
		if cv_p != Vector3.ZERO:
			var cv := world_to_map(cv_p)
			draw_rect(Rect2(cv - Vector2(7, 4), Vector2(14, 3)), Color("#dba648"), true)
			draw_rect(Rect2(cv - Vector2(7, -1), Vector2(14, 3)), Color("#dba648"), true)
			var cv_tag := "IRONWAKE · MAIL" if bool(state.get("convoy_mail", false)) else "IRONWAKE"
			draw_string(font, cv + Vector2(10, -8), cv_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#f7d586"))

		# Opt-In Guild Acoustic Distress Flare beacon!
		if bool(state.get("sos_active", false)):
			var spt := world_to_map(state["sos_pos"])
			var scol := Color("#ff6c4a")
			draw_arc(spt, 16.0, 0.0, TAU, 22, Color(scol, 0.55), 1.6)
			draw_arc(spt, 10.0, 0.0, TAU, 18, scol, 2.2)
			draw_circle(spt, 4.5, Color("#ffd278"))
			draw_string(font, spt + Vector2(12, -10), "SOS · " + str(state.get("sos_name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#ffb094"))

		# Active objective dashed course line
		var pl_pt := world_to_map(state["player_pos"])
		var tgt_pos: Vector3 = state.get("target_pos", Vector3.ZERO)
		if tgt_pos != Vector3.ZERO:
			var tgt_pt := world_to_map(tgt_pos)
			draw_dashed_line(pl_pt, tgt_pt, Color(PaletteRef.LANTERN, 0.65), 1.6, 7.0)

		# Claimable / Built Crown Mesa Base Sites (diamond markers offset cleanly from sea ports)
		var pin_id: String = str(state.get("pin_id", ""))
		for ms in state.get("mesa_sites", []):
			var mpt := world_to_map(ms["pos"]) + Vector2(-10, -10)
			var mtiers: int = int(ms.get("tiers", 0))
			var mid: String = "mesa:" + str(ms["id"])
			var mcol := Color("#8ee6bc") if mtiers > 0 else Color("#d8c78a")
			var diamond := PackedVector2Array([
				mpt + Vector2(0, -5.5), mpt + Vector2(5.5, 0),
				mpt + Vector2(0, 5.5), mpt + Vector2(-5.5, 0),
			])
			draw_colored_polygon(diamond, mcol if mtiers > 0 else Color(mcol, 0.55))
			if pin_id == mid or _hovered_id == mid:
				draw_arc(mpt, 9.5, 0.0, TAU, 16, Color("#8ee6bc"), 1.8)
			if mtiers > 0:
				draw_string(font, mpt + Vector2(-24, -8), "MESA %d/4" % mtiers, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#a7f0e0"))

		# Grand 4-Biome Outer Landmarks (clickable to pin!)
		for lm in ChartRef.Biomes.GRAND_LANDMARKS:
			var lmid := "grand:" + str(lm["id"])
			var lpt := world_to_map(lm["pos"])
			var kind := str(lm["kind"])
			var lcol := Color("#55ebd8") if kind == "balloon_hub" else (Color("#e87554") if kind == "pirate_reef" else (Color("#a4d2ff") if kind == "high_citadel" else PaletteRef.SAND_GOLD))
			draw_arc(lpt, 13.5, 0.0, TAU, 20, Color(lcol, 0.72), 1.8)
			draw_circle(lpt, 5.5, lcol)
			if pin_id == lmid or _hovered_id == lmid:
				draw_arc(lpt, 18.0, 0.0, TAU, 22, PaletteRef.BRASS_BRIGHT, 2.0)
			var loff: Vector2 = lm["label_off"]
			draw_string(font, lpt + loff, str(lm["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, lcol.lightened(0.18))

		# Plot all 10 archipelago ports
		for spec in ChartRef.PORTS:
			var pid: String = spec["id"]
			var pt := world_to_map(spec["pos"])
			var is_pin := pid == pin_id
			var is_hover := pid == _hovered_id
			# Shallow mint shelf halo
			draw_circle(pt, 16.0 if pid in ["wrens", "kiln_bay", "bellwater", "port_orlov"] else 12.0, Color("#3a7c77", 0.28))
			if pid == "kettle" and bool(state.get("kettle_open", false)):
				draw_arc(pt, 15.0, 0.0, TAU, 20, PaletteRef.LANTERN, 2.0)
			if pid == "kiln_bay" and bool(state.get("ferry_home", false)):
				draw_arc(pt, 18.0, 0.0, TAU, 24, Color("#f2b563", 0.85), 2.0)
			if pid == "port_orlov":
				draw_arc(pt, 14.0, 0.0, TAU, 8, Color("#d49e46", 0.85), 1.8)
			var dot_col := PaletteRef.LANTERN if pid in ["wrens", "kiln_bay", "port_orlov"] else Color("#b7d9ce")
			if is_pin:
				dot_col = Color("#8ee6bc")
				draw_arc(pt, 12.0, 0.0, TAU, 20, dot_col, 2.2)
			elif is_hover:
				draw_arc(pt, 11.0, 0.0, TAU, 18, PaletteRef.LANTERN, 1.6)
			draw_circle(pt, 5.2 if pid in ["wrens", "kiln_bay", "port_orlov"] else 4.0, dot_col)
			# Base upgrade stars around Wren's Grotto
			if pid == "wrens":
				var bcount: int = int(state.get("base_count", 0))
				for bi in bcount:
					draw_circle(pt + Vector2(-7.0 + float(bi) * 7.0, -11.0), 2.3, PaletteRef.LANTERN)
			var off: Vector2 = spec["label_off"]
			draw_string(font, pt + off, str(spec["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11,
				Color("#d9f7e6") if is_pin else (PaletteRef.LANTERN if pid in ["wrens", "kiln_bay", "port_orlov"] else PaletteRef.SAIL))

		# Parked second boat marker
		var pk_pos: Vector3 = state.get("parked_pos", Vector3.ZERO)
		if pk_pos != Vector3.ZERO:
			var pk_pt := world_to_map(pk_pos) + Vector2(-8, 12)
			draw_rect(Rect2(pk_pt - Vector2(3.5, 3.5), Vector2(7, 7)), Color("#9ad9c8"), true)
			draw_string(font, pk_pt + Vector2(6, 4), str(state.get("parked_name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#9ad9c8"))

		# Cormorant dirigible marker
		var corm_pos: Vector3 = state.get("cormorant_pos", Vector3.ZERO)
		if corm_pos != Vector3.ZERO:
			var cp := world_to_map(corm_pos) + Vector2(10, -12)
			draw_rect(Rect2(cp - Vector2(6, 3), Vector2(12, 6)), PaletteRef.SAIL, true)
			draw_string(font, cp + Vector2(8, 3), "CORMORANT", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#cfe2d7"))

		# Player aircraft oriented chevron
		var yaw: float = float(state.get("player_yaw", 0.0))
		var fwd := Vector2(sin(yaw), -cos(yaw))
		var right := Vector2(cos(yaw), sin(yaw))
		var poly := PackedVector2Array([
			pl_pt + fwd * 9.5,
			pl_pt - fwd * 6.0 + right * 6.5,
			pl_pt - fwd * 2.5,
			pl_pt - fwd * 6.0 - right * 6.5,
		])
		draw_arc(pl_pt, 13.0, 0.0, TAU, 20, Color(PaletteRef.VERMILION, 0.55), 1.4)
		draw_colored_polygon(poly, PaletteRef.VERMILION.lightened(0.18))
