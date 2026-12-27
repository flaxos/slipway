extends PanelContainer
## Styled character radio & quayside dialogue card with procedural vector portraits.

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")

const CAST := {
	"jack": {
		"name": "Barnacle Jack",
		"role": "Harbour Master · First Slip",
		"accent": Color("#e8a855"),
		"coat": Color("#8b5a3c"),
		"hat": Color("#46595b"),
		"hair": Color("#d8d0c2"),
		"skin": Color("#e5bc96"),
		"prop": "goggles",
	},
	"wren": {
		"name": "Wren",
		"role": "Slipway Machinist · Grotto",
		"accent": Color("#d96b4e"),
		"coat": Color("#4c6f65"),
		"hat": Color("#b84b39"),
		"hair": Color("#4b352a"),
		"skin": Color("#e8bfa0"),
		"prop": "bandana",
	},
	"sora": {
		"name": "Sora",
		"role": "Master Weaver · Wren's High Loom",
		"accent": Color("#f0b53e"),
		"coat": Color("#9c3329"),
		"hat": Color("#d49a38"),
		"hair": Color("#2d2428"),
		"skin": Color("#e6be9c"),
		"prop": "bandana",
	},
	"iona": {
		"name": "Iona Vale",
		"role": "Chief Rigger · Sheltered Slip",
		"accent": Color("#6fc2b4"),
		"coat": Color("#2f636b"),
		"hat": Color("#2a4d54"),
		"hair": Color("#3a2b28"),
		"skin": Color("#dfb394"),
		"prop": "hood",
	},
	"ada": {
		"name": "Ada",
		"role": "Boiler Foreman · Kiln Works",
		"accent": Color("#e6854d"),
		"coat": Color("#9c4f3d"),
		"hat": Color("#3c4b4a"),
		"hair": Color("#2e2625"),
		"skin": Color("#cf9a78"),
		"prop": "visor",
	},
	"tessa": {
		"name": "Tessa",
		"role": "Harbormaster · Far Lantern Raft",
		"accent": Color("#66c4b8"),
		"coat": Color("#3b6e6c"),
		"hat": Color("#c89342"),
		"hair": Color("#4a3428"),
		"skin": Color("#e0b692"),
		"prop": "souwester",
	},
	"mara": {
		"name": "Mara",
		"role": "Ferry Skipper · Cinder Bell",
		"accent": Color("#f2b563"),
		"coat": Color("#2c586b"),
		"hat": Color("#224252"),
		"hair": Color("#5c3a2b"),
		"skin": Color("#e3b490"),
		"prop": "captain",
	},
	"nell": {
		"name": "Nell",
		"role": "Ferry Pilot · Fleet Crew",
		"accent": Color("#89ba84"),
		"coat": Color("#547855"),
		"hat": Color("#6b4c38"),
		"hair": Color("#c98a4a"),
		"skin": Color("#ecc6a6"),
		"prop": "aviator",
	},
	"plover": {
		"name": "Plover",
		"role": "Launch Skipper · Outer Reach",
		"accent": Color("#88b8c9"),
		"coat": Color("#48626e"),
		"hat": Color("#cfa04e"),
		"hair": Color("#6d5948"),
		"skin": Color("#dfb18e"),
		"prop": "souwester",
	},
	"vance": {
		"name": "Factor Vance",
		"role": "Harbourmaster · Port Orlov",
		"accent": Color("#e6b355"),
		"coat": Color("#b8843b"),
		"hat": Color("#38474c"),
		"hair": Color("#4a3d33"),
		"skin": Color("#e3ba98"),
		"prop": "monocle",
	},
	"sera": {
		"name": "Captain Sera",
		"role": "Red-Pennant Ace · Corsair",
		"accent": Color("#e86452"),
		"coat": Color("#b53d3d"),
		"hat": Color("#542b29"),
		"hair": Color("#2b1e1c"),
		"skin": Color("#e6bc9c"),
		"prop": "corsair",
	},
	"tomas": {
		"name": "Tomas",
		"role": "Harbour Shipwright · First Light",
		"accent": Color("#6cc9b0"),
		"coat": Color("#395466"),
		"hat": Color("#486970"),
		"hair": Color("#3b2d24"),
		"skin": Color("#d6a37e"),
		"prop": "beanie",
	},
	"maren": {
		"name": "Maren",
		"role": "Rigging & Crane Hand · First Light",
		"accent": Color("#e8a84a"),
		"coat": Color("#3b6482"),
		"hat": Color("#cfa04e"),
		"hair": Color("#4a3326"),
		"skin": Color("#e4ba96"),
		"prop": "souwester",
	},
	"nora": {
		"name": "Nora",
		"role": "Commuter Hand · Reef Crossing",
		"accent": Color("#7be0b4"),
		"coat": Color("#4c6f65"),
		"hat": Color("#b84b39"),
		"hair": Color("#3d2b24"),
		"skin": Color("#e2b895"),
		"prop": "bandana",
	},
	"porter_bram": {
		"name": "Bram",
		"role": "Reef Commuter · Wharf Shipwright",
		"accent": Color("#88b8c9"),
		"coat": Color("#546e68"),
		"hat": Color("#6b4c38"),
		"hair": Color("#4a3628"),
		"skin": Color("#d8a782"),
		"prop": "beanie",
	},
	"bram": {
		"name": "Gunner Bram",
		"role": "Dorsal & Deck Turret Chief",
		"accent": Color("#e8a84a"),
		"coat": Color("#4a3628"),
		"hat": Color("#323840"),
		"hair": Color("#473428"),
		"skin": Color("#d9a982"),
		"prop": "goggles",
	},
	"bruno": {
		"name": "Bruno",
		"role": "Quartermaster · Blackwater Cave",
		"accent": Color("#f0b23a"),
		"coat": Color("#8c3b2b"),
		"hat": Color("#2b241f"),
		"hair": Color("#3a2c24"),
		"skin": Color("#dca882"),
		"prop": "captain",
	},
}

var portrait: _PortraitBadge
var speaker_label: Label
var role_label: Label
var channel_badge: Label
var body_label: Label
var dismiss_btn: Button
var accent_bar: ColorRect

var remaining := 0.0
var total_duration := 8.5
var current_speaker := ""
var current_line := ""
var _fade := 0.0

func _ready() -> void:
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_left = -396
	offset_right = -20
	offset_top = 16
	offset_bottom = 132
	custom_minimum_size = Vector2(376, 0)
	mouse_filter = Control.MOUSE_FILTER_PASS

	add_theme_stylebox_override("panel", UiCraft.make_panel_style("brass_card", 14, 10, true))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)

	accent_bar = ColorRect.new()
	accent_bar.custom_minimum_size = Vector2(4, 0)
	accent_bar.color = Palette.BRASS_BRIGHT
	accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(accent_bar)

	portrait = _PortraitBadge.new()
	portrait.custom_minimum_size = Vector2(54, 54)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait.clip_contents = true
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(portrait)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(header)

	speaker_label = Label.new()
	speaker_label.add_theme_font_size_override("font_size", 14)
	speaker_label.add_theme_color_override("font_color", Palette.LANTERN)
	header.add_child(speaker_label)

	channel_badge = Label.new()
	channel_badge.add_theme_font_size_override("font_size", 10)
	channel_badge.add_theme_color_override("font_color", Color("#9ec6b9"))
	channel_badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	channel_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	channel_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(channel_badge)

	dismiss_btn = Button.new()
	dismiss_btn.text = "×"
	dismiss_btn.focus_mode = Control.FOCUS_NONE
	dismiss_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	dismiss_btn.add_theme_font_size_override("font_size", 13)
	dismiss_btn.add_theme_color_override("font_color", Color("#9ec6b9"))
	dismiss_btn.add_theme_color_override("font_hover_color", Palette.LANTERN)
	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(Palette.IRON_PANEL, 0.85)
	btn_style.border_color = Palette.BRASS_DIM
	btn_style.set_border_width_all(1)
	btn_style.set_corner_radius_all(2)
	btn_style.content_margin_left = 6
	btn_style.content_margin_right = 6
	btn_style.content_margin_top = 0
	btn_style.content_margin_bottom = 1
	dismiss_btn.add_theme_stylebox_override("normal", btn_style)
	dismiss_btn.add_theme_stylebox_override("hover", btn_style)
	dismiss_btn.add_theme_stylebox_override("pressed", btn_style)
	dismiss_btn.pressed.connect(dismiss)
	header.add_child(dismiss_btn)

	role_label = Label.new()
	role_label.add_theme_font_size_override("font_size", 11)
	role_label.add_theme_color_override("font_color", Color("#9abfb2"))
	col.add_child(role_label)

	body_label = Label.new()
	body_label.custom_minimum_size.x = 282
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_label.add_theme_font_size_override("font_size", 13)
	body_label.add_theme_color_override("font_color", Palette.SAIL)
	col.add_child(body_label)

	hide()

static func parse_speaker(message: String) -> Dictionary:
	var trimmed := message.strip_edges()
	var colon := trimmed.find(":")
	if colon <= 0 or colon > 24:
		return {}
	var head := trimmed.substr(0, colon).strip_edges().to_lower()
	var line := trimmed.substr(colon + 1).strip_edges()
	if line.is_empty():
		return {}
	for id in CAST:
		if head == id or head.begins_with(id + " ") or head.ends_with(" " + id) or head == str(CAST[id]["name"]).to_lower():
			return {"id": id, "line": line}
	return {}

func show_beat(speaker_id: String, line: String, channel := "RADIO", duration := 8.5) -> void:
	var id := speaker_id.to_lower()
	if not CAST.has(id):
		return
	var spec: Dictionary = CAST[id]
	current_speaker = id
	current_line = line
	total_duration = maxf(3.0, duration)
	remaining = total_duration
	_fade = 1.0
	portrait.set_character(spec)
	speaker_label.text = str(spec["name"]).to_upper()
	speaker_label.add_theme_color_override("font_color", spec["accent"])
	role_label.text = str(spec["role"])
	channel_badge.text = channel.to_upper()
	body_label.text = line
	if accent_bar != null:
		accent_bar.color = spec["accent"]
	modulate.a = 1.0
	show()
	call_deferred("_fit_height")

func _fit_height() -> void:
	if not visible:
		return
	var h := maxf(88.0, get_combined_minimum_size().y)
	offset_bottom = offset_top + h

func dismiss() -> void:
	remaining = 0.0
	_fade = 0.0
	hide()

func tick_card(dt: float, hud_visible: bool) -> void:
	if not hud_visible:
		visible = false
		return
	if remaining > 0.0:
		remaining = maxf(0.0, remaining - dt)
		visible = true
		var alpha := clampf(remaining / 0.85, 0.0, 1.0) if remaining < 0.85 else 1.0
		modulate.a = alpha
		if remaining <= 0.0:
			visible = false
	else:
		visible = false

class _PortraitBadge extends Control:
	var spec: Dictionary = {}

	func set_character(character: Dictionary) -> void:
		spec = character
		queue_redraw()

	func _draw() -> void:
		if spec.is_empty():
			return
		var w := size.x
		var h := size.y
		var cx := w * 0.5
		var accent: Color = spec["accent"]
		var coat: Color = spec["coat"]
		var hat: Color = spec["hat"]
		var hair: Color = spec["hair"]
		var skin: Color = spec["skin"]
		var prop: String = str(spec.get("prop", ""))

		# Medallion backdrop
		draw_rect(Rect2(0, 0, w, h), Color("#173638"), true)
		draw_circle(Vector2(cx, h * 0.44), w * 0.43, accent.darkened(0.62))
		# Shoulders / coat
		draw_circle(Vector2(cx, h * 1.04), w * 0.44, coat)
		# Scarf / collar detail
		if prop == "captain" or prop == "aviator":
			draw_rect(Rect2(cx - 10, h * 0.68, 20, 7), Color("#f0e1c0"), true)
		elif prop == "corsair":
			draw_rect(Rect2(cx - 12, h * 0.66, 24, 8), Color("#d6423a"), true)
			draw_rect(Rect2(cx + 5, h * 0.72, 8, 12), Color("#b5302a"), true)
		elif prop == "monocle":
			draw_rect(Rect2(cx - 10, h * 0.68, 20, 7), Color("#f5e3be"), true)
		elif prop == "hood":
			draw_circle(Vector2(cx, h * 0.48), 16.5, coat.darkened(0.18))
		# Neck + face
		draw_rect(Rect2(cx - 4.5, h * 0.57, 9, 10), skin.darkened(0.12), true)
		draw_circle(Vector2(cx, h * 0.45), 11.5, skin)
		# Hair back / sides
		draw_arc(Vector2(cx, h * 0.43), 12.2, PI * 0.95, PI * 2.05, 16, hair, 4.5)
		if prop == "goggles":
			# Jack's weathered beard
			draw_arc(Vector2(cx, h * 0.48), 10.5, 0.25, PI - 0.25, 14, hair, 5.0)
		# Eyes & warm smile
		draw_circle(Vector2(cx - 4.0, h * 0.44), 1.4, Color("#1f2d2e"))
		draw_circle(Vector2(cx + 4.0, h * 0.44), 1.4, Color("#1f2d2e"))
		draw_arc(Vector2(cx, h * 0.49), 4.0, 0.25, PI - 0.25, 10, Color("#6e4334"), 1.3)
		# Distinctive headwear / props
		match prop:
			"captain":
				draw_rect(Rect2(cx - 12, h * 0.24, 24, 6), hat, true)
				draw_rect(Rect2(cx - 14, h * 0.30, 28, 3.5), hat.darkened(0.35), true)
				draw_rect(Rect2(cx - 11, h * 0.28, 22, 2.0), accent, true)
			"visor":
				draw_rect(Rect2(cx - 12, h * 0.24, 24, 7), hat, true)
				draw_rect(Rect2(cx - 13, h * 0.31, 26, 3.0), accent, true)
			"bandana":
				draw_rect(Rect2(cx - 12, h * 0.26, 24, 6), hat, true)
				draw_circle(Vector2(cx + 12, h * 0.30), 3.0, hat)
			"goggles":
				draw_rect(Rect2(cx - 12, h * 0.23, 24, 7), hat, true)
				draw_circle(Vector2(cx - 5, h * 0.29), 3.4, accent)
				draw_circle(Vector2(cx + 5, h * 0.29), 3.4, accent)
				draw_circle(Vector2(cx - 5, h * 0.29), 1.8, Color("#88c4c2"))
				draw_circle(Vector2(cx + 5, h * 0.29), 1.8, Color("#88c4c2"))
			"aviator":
				draw_arc(Vector2(cx, h * 0.41), 12.5, PI, TAU, 16, hat, 5.5)
				draw_circle(Vector2(cx - 4.5, h * 0.30), 3.2, Color("#d4a24e"))
				draw_circle(Vector2(cx + 4.5, h * 0.30), 3.2, Color("#d4a24e"))
			"souwester":
				draw_colored_polygon(PackedVector2Array([
					Vector2(cx - 16, h * 0.34), Vector2(cx - 10, h * 0.21),
					Vector2(cx + 10, h * 0.21), Vector2(cx + 16, h * 0.34),
				]), hat)
			"monocle":
				draw_rect(Rect2(cx - 12, h * 0.23, 24, 6), hat, true)
				draw_rect(Rect2(cx - 14, h * 0.29, 28, 3.0), accent, true)
				draw_arc(Vector2(cx + 4.2, h * 0.44), 3.6, 0.0, TAU, 14, accent, 1.4)
				draw_line(Vector2(cx + 7.8, h * 0.45), Vector2(cx + 8.5, h * 0.64), accent, 1.0)
			"corsair":
				draw_arc(Vector2(cx, h * 0.41), 12.6, PI, TAU, 16, hat, 5.2)
				draw_circle(Vector2(cx - 4.5, h * 0.29), 3.3, Color("#e8c87a"))
				draw_circle(Vector2(cx + 4.5, h * 0.29), 3.3, Color("#e8c87a"))
				draw_circle(Vector2(cx - 4.5, h * 0.29), 1.8, Color("#9ad5d2"))
				draw_circle(Vector2(cx + 4.5, h * 0.29), 1.8, Color("#9ad5d2"))
			"beanie":
				draw_arc(Vector2(cx, h * 0.39), 12.4, PI, TAU, 16, hat, 6.2)
				draw_rect(Rect2(cx - 12.5, h * 0.29, 25, 4.2), accent, true)
		# Brass frame border
		draw_rect(Rect2(0.5, 0.5, w - 1.0, h - 1.0), accent, false, 2.0)
