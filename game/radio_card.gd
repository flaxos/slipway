extends PanelContainer
## Styled character radio & quayside dialogue card with painted cast portraits.

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")

const PORTRAIT_ATLAS := preload("res://game/assets/portraits/mp5_maritime_cast.webp")
const PORTRAIT_CELL := 128

const CAST := {
	"jack": {
		"portrait": 0,
		"name": "Barnacle Jack",
		"role": "Harbour Master · First Slip",
		"accent": Color("#e8a855"),
	},
	"wren": {
		"portrait": 1,
		"name": "Wren",
		"role": "Slipway Machinist · Grotto",
		"accent": Color("#d96b4e"),
	},
	"sora": {
		"portrait": 2,
		"name": "Sora",
		"role": "Master Weaver · Wren's High Loom",
		"accent": Color("#f0b53e"),
	},
	"iona": {
		"portrait": 3,
		"name": "Iona Vale",
		"role": "Chief Rigger · Sheltered Slip",
		"accent": Color("#6fc2b4"),
	},
	"ada": {
		"portrait": 4,
		"name": "Ada",
		"role": "Boiler Foreman · Kiln Works",
		"accent": Color("#e6854d"),
	},
	"tessa": {
		"portrait": 5,
		"name": "Tessa",
		"role": "Harbormaster · Far Lantern Raft",
		"accent": Color("#66c4b8"),
	},
	"mara": {
		"portrait": 6,
		"name": "Mara",
		"role": "Ferry Skipper · Cinder Bell",
		"accent": Color("#f2b563"),
	},
	"nell": {
		"portrait": 7,
		"name": "Nell",
		"role": "Ferry Pilot · Fleet Crew",
		"accent": Color("#89ba84"),
	},
	"plover": {
		"portrait": 8,
		"name": "Plover",
		"role": "Launch Skipper · Outer Reach",
		"accent": Color("#88b8c9"),
	},
	"vance": {
		"portrait": 9,
		"name": "Factor Vance",
		"role": "Harbourmaster · Port Orlov",
		"accent": Color("#e6b355"),
	},
	"sera": {
		"portrait": 10,
		"name": "Captain Sera",
		"role": "Red-Pennant Ace · Corsair",
		"accent": Color("#e86452"),
	},
	"tomas": {
		"portrait": 11,
		"name": "Tomas",
		"role": "Harbour Shipwright · First Light",
		"accent": Color("#6cc9b0"),
	},
	"maren": {
		"portrait": 12,
		"name": "Maren",
		"role": "Rigging & Crane Hand · First Light",
		"accent": Color("#e8a84a"),
	},
	"nora": {
		"portrait": 13,
		"name": "Nora",
		"role": "Commuter Hand · Reef Crossing",
		"accent": Color("#7be0b4"),
	},
	"porter_bram": {
		"portrait": 14,
		"name": "Bram",
		"role": "Reef Commuter · Wharf Shipwright",
		"accent": Color("#88b8c9"),
	},
	"bram": {
		"portrait": 15,
		"name": "Gunner Bram",
		"role": "Dorsal & Deck Turret Chief",
		"accent": Color("#e8a84a"),
	},
	"bruno": {
		"portrait": 16,
		"name": "Bruno",
		"role": "Quartermaster · Blackwater Cave",
		"accent": Color("#f0b23a"),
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
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_left = -408
	offset_right = -20
	offset_top = 50
	offset_bottom = 166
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
	channel_badge.clip_text = true
	channel_badge.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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
	role_label.clip_text = true
	role_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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
	var cell := -1
	var accent: Color

	func set_character(character: Dictionary) -> void:
		cell = character["portrait"]
		accent = character["accent"]
		queue_redraw()

	func _draw() -> void:
		if cell < 0:
			return
		var rect := Rect2(Vector2.ZERO, size)
		@warning_ignore("integer_division")
		var offset := Vector2(cell % 3, cell / 3) * PORTRAIT_CELL
		var tile := Rect2(offset, Vector2.ONE * PORTRAIT_CELL)
		draw_texture_rect_region(PORTRAIT_ATLAS, rect, tile)
		draw_rect(rect.grow(-0.5), accent, false, 1.0)
