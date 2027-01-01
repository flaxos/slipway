extends Label3D
## Shared camera-distance fade for world signs. Machine badges can add a second
## line when inspected, while their existing interaction prompts stay independent.

const INSPECT_DISTANCE := 16.0
const INSPECT_DOT := 0.94

var fade_distance := 12.0
var _summary := ""
var _detail := ""
var _inspectable := false
var _inspecting := false
var _next_sample := 0.0
var _fade := 1.0
var _base_color: Color
var _base_outline: Color
var _applied_color: Color
var _applied_outline: Color

func _ready() -> void:
	if is_zero_approx(visibility_range_end):
		visibility_range_end = 60.0
	_base_color = modulate
	_base_outline = outline_modulate
	_applied_color = modulate
	_applied_outline = outline_modulate
	# Stagger distance checks across spawned signs.
	_next_sample = float(get_instance_id() % 8) * 0.01

func set_content(summary: String, detail: String) -> void:
	if _inspectable and _summary == summary and _detail == detail:
		return
	_summary = summary
	_detail = detail
	_inspectable = true
	_update_text()

func _update_text() -> void:
	var display := _summary + "\n" + _detail if _inspecting else _summary
	if text != display:
		text = display

func set_sign_color(color: Color) -> void:
	_base_color = color
	_applied_color = Color(color, color.a * _fade)
	if modulate != _applied_color:
		modulate = _applied_color

func _process(delta: float) -> void:
	_next_sample -= delta
	if _next_sample > 0.0:
		return
	_next_sample = 0.08
	if not is_visible_in_tree():
		return
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		refresh_for_camera(camera)

func refresh_for_camera(camera: Camera3D) -> void:
	var offset := global_position - camera.global_position
	var distance := offset.length()
	_fade = 1.0 - smoothstep(visibility_range_end - fade_distance, visibility_range_end, distance)
	if modulate != _applied_color:
		_base_color = modulate
	if outline_modulate != _applied_outline:
		_base_outline = outline_modulate
	_applied_color = Color(_base_color, _base_color.a * _fade)
	_applied_outline = Color(_base_outline, _base_outline.a * _fade)
	if modulate != _applied_color:
		modulate = _applied_color
	if outline_modulate != _applied_outline:
		outline_modulate = _applied_outline
	if _inspectable:
		var close_and_facing := distance <= INSPECT_DISTANCE and (
			distance < 0.01 or offset.dot(-camera.global_basis.z) >= distance * INSPECT_DOT)
		_inspecting = close_and_facing or camera.has_meta(&"building")
		_update_text()
