extends RefCounted
## Milestone R7 · Customisable Flight Controls, Axis Inversion, Mouse Yoke & Key Rebinding Profile.
## Persisted independently in user://slipway-controls-v1.json so player preferences never
## interfere with career logbook saves or isolated disposable previews.

const DEFAULT_PATH := "user://slipway-controls-v1.json"

const ACTION_DEFS := [
	{"id": "throttle_up", "label": "Throttle Up / Forward", "default": KEY_W, "group": "flight"},
	{"id": "throttle_down", "label": "Throttle Down / Back", "default": KEY_S, "group": "flight"},
	{"id": "pitch_up", "label": "Pitch Up / Climb", "default": KEY_UP, "group": "flight"},
	{"id": "pitch_down", "label": "Pitch Down / Dive", "default": KEY_DOWN, "group": "flight"},
	{"id": "turn_left", "label": "Turn / Bank Left", "default": KEY_A, "group": "flight"},
	{"id": "turn_right", "label": "Turn / Bank Right", "default": KEY_D, "group": "flight"},
	{"id": "boost", "label": "Hop / Broadside / Deck Fire", "default": KEY_SPACE, "group": "flight"},
	{"id": "interact", "label": "Context Action / Dock", "default": KEY_F, "group": "actions"},
	{"id": "fire_guns", "label": "Nose / Deck Cannons", "default": KEY_CTRL, "group": "actions"},
	{"id": "harpoon", "label": "Harpoon / Sprint (Foot)", "default": KEY_SHIFT, "group": "actions"},
	{"id": "walk_deck", "label": "Board Craft / Step Ashore", "default": KEY_E, "group": "actions"},
	{"id": "tool_1", "label": "Tool 1 · Hammer", "default": KEY_1, "group": "actions"},
	{"id": "tool_2", "label": "Tool 2 · Salvage Hook", "default": KEY_2, "group": "actions"},
	{"id": "tool_3", "label": "Tool 3 · Oil Lantern", "default": KEY_3, "group": "actions"},
	{"id": "tool_next", "label": "Cycle Belt Tool", "default": KEY_Q, "group": "actions"},
	{"id": "build_mode", "label": "Build Kit Mode", "default": KEY_B, "group": "actions"},
	{"id": "stake_site", "label": "Stake Staged Site (Build)", "default": KEY_V, "group": "actions"},
	{"id": "deconstruct", "label": "Deconstruct / Refund", "default": KEY_X, "group": "actions"},
	{"id": "rig_cable", "label": "Rig Cableway / Line", "default": KEY_R, "group": "actions"},
	{"id": "ride_zip", "label": "Ride Zip-Line / Hoist", "default": KEY_Z, "group": "actions"},
	{"id": "carrier_helm", "label": "310m Carrier Helm", "default": KEY_H, "group": "actions"},
	{"id": "chart_table", "label": "Archipelago Chart", "default": KEY_M, "group": "company"},
	{"id": "cargo_ledger", "label": "Cargo & Custody Ledger", "default": KEY_L, "group": "company"},
	{"id": "visitor_board", "label": "Visitor & Crew Board", "default": KEY_T, "group": "company"},
	{"id": "timetable", "label": "Timetable & Civic", "default": KEY_J, "group": "company"},
	{"id": "fleet_hangar", "label": "Fleet Hangar", "default": KEY_G, "group": "company"},
	{"id": "sky_harbour", "label": "Sky Harbour Mast", "default": KEY_K, "group": "company"},
	{"id": "cycle_compass", "label": "Cycle Compass Beacon", "default": KEY_N, "group": "flight"},
]

# Axis flipping, flight yoke swaps & analog feel settings
var invert_pitch := false
var invert_yaw := false
var invert_throttle := false
var swap_pitch_throttle := false
var mouse_flight := false
var invert_mouse_y := false
var pitch_sensitivity := 1.0
var turn_sensitivity := 1.0
var camera_shake := 1.0
var graphics_preset := "high"
var bindings: Dictionary = {}

func _init() -> void:
	reset_defaults()

func reset_defaults() -> void:
	invert_pitch = false
	invert_yaw = false
	invert_throttle = false
	swap_pitch_throttle = false
	mouse_flight = false
	invert_mouse_y = false
	pitch_sensitivity = 1.0
	turn_sensitivity = 1.0
	camera_shake = 1.0
	graphics_preset = "high"
	bindings.clear()
	for d in ACTION_DEFS:
		bindings[str(d["id"])] = int(d["default"])

func apply_preset(preset_id: String) -> String:
	reset_defaults()
	match preset_id:
		"flight_sim":
			swap_pitch_throttle = true
			invert_pitch = true
			return "Preset: Flight Sim (W/S Inverted Pitch · ↑/↓ Throttle · A/D Turn)"
		"mouse_yoke":
			mouse_flight = true
			invert_mouse_y = false
			return "Preset: Mouse Yoke + WASD (Move mouse to pitch & steer · W/S Throttle)"
		_:
			return "Preset: Slipway Classic (W/S Throttle · ↑/↓ Pitch · A/D Turn)"

func key_for(action_id: String) -> int:
	if bindings.has(action_id):
		return int(bindings[action_id])
	for d in ACTION_DEFS:
		if str(d["id"]) == action_id:
			return int(d["default"])
	return KEY_NONE

func set_binding(action_id: String, key_code: int) -> bool:
	if not bindings.has(action_id) or key_code <= 0 or key_code == KEY_ESCAPE or key_code == KEY_F1:
		return false
	var prev_code := int(bindings[action_id])
	# If another action already holds key_code, cleanly swap them so nothing gets unbound!
	for other_id in bindings:
		if str(other_id) != action_id and int(bindings[other_id]) == key_code:
			bindings[other_id] = prev_code
			break
	bindings[action_id] = key_code
	return true

static func key_label(code: int) -> String:
	match code:
		KEY_UP: return "↑"
		KEY_DOWN: return "↓"
		KEY_LEFT: return "←"
		KEY_RIGHT: return "→"
		KEY_SPACE: return "Space"
		KEY_CTRL: return "Ctrl"
		KEY_SHIFT: return "Shift"
		KEY_ALT: return "Alt"
		KEY_TAB: return "Tab"
		KEY_ENTER: return "Enter"
		KEY_BACKSPACE: return "Bksp"
		KEY_COMMA: return ","
		KEY_PERIOD: return "."
		KEY_SLASH: return "/"
		_:
			var s := OS.get_keycode_string(code)
			return s if not s.is_empty() else "Key%d" % code

## Transforms raw (power, nose, turn) inputs according to active axis flips,
## W/S<->Up/Down swap, and analog sensitivity multipliers.
## With default settings this is an exact identity transform (preserving all replays).
func apply_axes(raw_power: float, raw_nose: float, raw_turn: float, mouse_pitch := 0.0, mouse_turn := 0.0) -> Dictionary:
	var p := raw_nose if swap_pitch_throttle else raw_power
	var n := raw_power if swap_pitch_throttle else raw_nose
	var t := raw_turn
	if invert_throttle:
		p = -p
	if invert_pitch:
		n = -n
	if invert_yaw:
		t = -t
	if mouse_flight:
		var mp := -mouse_pitch if invert_mouse_y else mouse_pitch
		var mt := -mouse_turn if invert_yaw else mouse_turn
		n = clampf(n + mp, -1.0, 1.0)
		t = clampf(t + mt, -1.0, 1.0)
	n = clampf(n * pitch_sensitivity, -1.45, 1.45)
	t = clampf(t * turn_sensitivity, -1.45, 1.45)
	return {"power": clampf(p, -1.0, 1.0), "nose": n, "turn": t}

func footer_summary(on_foot := false, on_skiff := false, in_build := false) -> String:
	if in_build:
		return "RMB Orbit · MMB/Shift+RMB Pan · Wheel Zoom · Q/E Rotate · LMB/%s Place · %s Stake Site · %s Refund · PgUp/Dn Elev · Tab Page · %s/Esc Exit" % [
			key_label(key_for("interact")),
			key_label(key_for("stake_site")),
			key_label(key_for("deconstruct")),
			key_label(key_for("build_mode")),
		]
	if on_skiff:
		return "%s/%s Motor · %s/%s Steer · %s Surge · %s Board / Ashore · %s Interact · %s Cargo · %s Port · %s Map" % [
			key_label(key_for("throttle_up")), key_label(key_for("throttle_down")),
			key_label(key_for("turn_left")), key_label(key_for("turn_right")),
			key_label(key_for("harpoon")), key_label(key_for("walk_deck")),
			key_label(key_for("interact")), key_label(key_for("cargo_ledger")),
			key_label(key_for("cycle_compass")), key_label(key_for("chart_table")),
		]
	if on_foot:
		return "%s/%s Walk · %s/%s Turn · %s Sprint · %s Interact · %s Cargo · %s Build Kit · %s Board · %s Map" % [
			key_label(key_for("throttle_up")), key_label(key_for("throttle_down")),
			key_label(key_for("turn_left")), key_label(key_for("turn_right")),
			key_label(key_for("harpoon")), key_label(key_for("interact")),
			key_label(key_for("cargo_ledger")),
			key_label(key_for("build_mode")), key_label(key_for("walk_deck")),
			key_label(key_for("chart_table")),
		]
	var th_k := "%s/%s" % [key_label(key_for("pitch_up" if swap_pitch_throttle else "throttle_up")), key_label(key_for("pitch_down" if swap_pitch_throttle else "throttle_down"))]
	var pt_k := "%s/%s" % [key_label(key_for("throttle_up" if swap_pitch_throttle else "pitch_up")), key_label(key_for("throttle_down" if swap_pitch_throttle else "pitch_down"))]
	var tr_k := "%s/%s" % [key_label(key_for("turn_left")), key_label(key_for("turn_right"))]
	var inv_tag := " [INV]" if invert_pitch else ""
	var my_tag := " · Mouse Yoke" if mouse_flight else ""
	return "%s Thr · %s Pitch%s · %s Turn · %s Board / Ashore · %s Interact · %s Map%s" % [
		th_k, pt_k, inv_tag, tr_k,
		key_label(key_for("walk_deck")),
		key_label(key_for("interact")),
		key_label(key_for("chart_table")),
		my_tag,
	]

func record() -> Dictionary:
	var b_out: Dictionary = {}
	for k in bindings:
		b_out[str(k)] = int(bindings[k])
	return {
		"version": 1,
		"invert_pitch": invert_pitch,
		"invert_yaw": invert_yaw,
		"invert_throttle": invert_throttle,
		"swap_pitch_throttle": swap_pitch_throttle,
		"mouse_flight": mouse_flight,
		"invert_mouse_y": invert_mouse_y,
		"pitch_sensitivity": pitch_sensitivity,
		"turn_sensitivity": turn_sensitivity,
		"camera_shake": camera_shake,
		"graphics_preset": graphics_preset,
		"bindings": b_out,
	}

func restore(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	if int(data.get("version", 0)) != 1:
		return false
	var ps := float(data.get("pitch_sensitivity", 1.0))
	var ts := float(data.get("turn_sensitivity", 1.0))
	var cs := float(data.get("camera_shake", 1.0))
	if not is_finite(ps) or not is_finite(ts) or not is_finite(cs):
		return false
	if ps < 0.4 or ps > 2.0 or ts < 0.4 or ts > 2.0 or cs < 0.0 or cs > 1.5:
		return false
	var gp: Variant = data.get("graphics_preset", "high")
	if not (gp is String) or not str(gp) in ["high", "low"]:
		return false
	var b_in = data.get("bindings", {})
	if not (b_in is Dictionary):
		return false
	var next_b: Dictionary = {}
	for d in ACTION_DEFS:
		var aid := str(d["id"])
		var code := int(b_in.get(aid, int(d["default"])))
		if code <= 0:
			return false
		next_b[aid] = code
	invert_pitch = bool(data.get("invert_pitch", false))
	invert_yaw = bool(data.get("invert_yaw", false))
	invert_throttle = bool(data.get("invert_throttle", false))
	swap_pitch_throttle = bool(data.get("swap_pitch_throttle", false))
	mouse_flight = bool(data.get("mouse_flight", false))
	invert_mouse_y = bool(data.get("invert_mouse_y", false))
	pitch_sensitivity = ps
	turn_sensitivity = ts
	camera_shake = cs
	graphics_preset = str(gp)
	bindings = next_b
	return true

func save_file(path := DEFAULT_PATH) -> Error:
	var file := FileAccess.open(path + ".pending", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(record(), "\t"))
	file.flush()
	var err := file.get_error()
	file.close()
	if err != OK:
		return err
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".pending"), ProjectSettings.globalize_path(path))

func load_file(path := DEFAULT_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var txt := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return false
	return restore(parsed)
