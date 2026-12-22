extends SceneTree
## Milestone R7 · Forged Brass & Bevelled Glass Cockpit Depth + Full Customisable Controls,
## Axis Flipping (Pitch / Yaw / Throttle / W-S Swap / Mouse Yoke) & Interactive Key Rebinding suite.

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Biomes = preload("res://game/biomes.gd")
const ControlSettings = preload("res://game/control_settings.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var settings_test_path := "user://controls-r7-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("R7 FAIL: " + label)

func tick(power := 0.0, nose := 0.0, turn := 0.0, keys := {}, boost := false) -> void:
	scene.step_controls(DT, power, nose, turn, boost, keys)

func tap(code: int) -> void:
	tick(0, 0, 0, {code: true})
	tick()

func capture(id: String) -> void:
	if capture_dir.is_empty():
		return
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and frame.get_size() == Vector2i(1280, 720), "Native 1280×720 frame " + id)
	if frame != null:
		check(frame.save_png(capture_dir.path_join(id + ".png")) == OK, "Capture " + id)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")

	# 1. Pure ControlSettings unit, preset, rebind collision-swap & persistence checks
	var cs := ControlSettings.new()
	var id_axes: Dictionary = cs.apply_axes(0.6, 0.4, -0.5)
	check(absf(float(id_axes["power"]) - 0.6) < 0.001 and absf(float(id_axes["nose"]) - 0.4) < 0.001 and absf(float(id_axes["turn"]) + 0.5) < 0.001, "Default control settings apply an exact identity axis transform")

	cs.apply_preset("flight_sim")
	check(cs.swap_pitch_throttle and cs.invert_pitch, "Flight Sim preset swaps W/S<->Up/Down and flips pitch axis")
	var fs_axes: Dictionary = cs.apply_axes(1.0, 0.8, 0.5)
	check(absf(float(fs_axes["power"]) - 0.8) < 0.001 and absf(float(fs_axes["nose"]) + 1.0) < 0.001, "Flight Sim axes route Up/Down to throttle and invert W/S pitch")

	cs.reset_defaults()
	cs.invert_yaw = true
	cs.invert_throttle = true
	cs.pitch_sensitivity = 1.4
	var fl_axes: Dictionary = cs.apply_axes(1.0, 0.5, 1.0)
	check(float(fl_axes["power"]) < -0.9 and float(fl_axes["turn"]) < -0.9 and absf(float(fl_axes["nose"]) - 0.7) < 0.01, "Axis flipping & pitch sensitivity scaling work cleanly")

	# Rebind key with duplicate-key swap protection
	check(cs.set_binding("interact", KEY_E), "Rebinding 'interact' onto existing key E succeeds")
	check(cs.key_for("interact") == KEY_E and cs.key_for("walk_deck") == KEY_F, "Rebinding onto an occupied key swaps cleanly instead of leaving an unbound action")

	# Isolated save/reload & strict corruption rejection
	check(cs.save_file(settings_test_path) == OK, "Saved custom control profile to isolated JSON file")
	var reloaded := ControlSettings.new()
	check(reloaded.load_file(settings_test_path), "Reloaded custom control profile cleanly from disk")
	check(reloaded.invert_yaw and reloaded.invert_throttle and absf(reloaded.pitch_sensitivity - 1.4) < 0.01 and reloaded.key_for("interact") == KEY_E, "All flipped axes, sensitivities & custom keybinds survive reload")
	if FileAccess.file_exists(settings_test_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(settings_test_path))

	check(not ControlSettings.new().restore({"version": 99}), "Rejects unknown settings schema version")
	check(not ControlSettings.new().restore({"version": 1, "pitch_sensitivity": 8.0, "bindings": {}}), "Rejects out-of-range pitch sensitivity")
	check(not ControlSettings.new().restore({"version": 1, "bindings": {"interact": -5}}), "Rejects negative invalid keycode")

	# 2. Boot live scene & verify Forged Brass 9-patch depth + Recessed Analog Dials
	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	root.add_child(scene)
	await physics_frame
	await physics_frame

	scene.career.leg = Career.Leg.COMPLETE
	scene.career.lift_working = true
	scene.career.lanterns.custody = Career.Lanterns.Custody.DELIVERED
	scene.career.clock = 208.0
	scene.career.scrip = 1450

	check(scene.cockpit_hud.hud_panel.get_theme_stylebox("panel") is StyleBoxTexture, "Top mission HUD uses procedural 9-patch Forged Brass & Riveted Iron depth texture")
	check(scene.cockpit_hud.instruments_panel.get_theme_stylebox("panel") is StyleBoxTexture, "Flight Instruments panel uses procedural 9-patch Forged Brass depth texture")
	check(scene.cockpit_hud.speed_dial != null and scene.cockpit_hud.alt_dial != null, "Recessed glass-domed Analog Airspeed & Altimeter Dials mounted in Cockpit HUD")
	check(scene.cockpit_hud.controls_btn != null and scene.cockpit_hud.controls_btn.visible, "Clickable [F1 · Controls & Axes] hardware plate mounted on bottom bar")

	# Airborne sunlit shot showing Forged Brass 9-patch panels, Analog Dials, Radio Card & clickable F1 button
	scene.sim.pos = Vector3(160.0, 74.0, -140.0)
	scene.sim.yaw = -0.35
	scene.sim.wet = false
	scene.sim.on_deck = false
	scene.sim.has_flown = true
	scene.sim.speed = 46.0
	scene.sim.throttle = 0.72
	scene.cockpit_hud.show_radio("wren", "Cockpit brass bezels riveted and analog airspeed & altimeter dials calibrated! Press F1 anytime to flip axes or rebind keys.", "COCKPIT", 8.0)
	for _i in 10:
		tick()
	check(scene.cockpit_hud.speed_dial.frac > 0.65 and scene.cockpit_hud.alt_dial.frac > 0.12, "Analog dials live-track airspeed & altitude cleanly")
	await capture("forged-brass-analog-cockpit")

	# 3. Open Controls & Axis Customisation panel (F1), check 1280x720 bounds, test presets & interactive rebinding!
	tap(KEY_F1)
	check(scene.settings_open and scene.settings_panel.visible, "F1 opens Forged Brass Controls & Axis Customisation overlay")
	check(not scene.cockpit_hud.action_tray.visible, "Opening Controls overlay cleanly hides bottom action tray")
	if not capture_dir.is_empty():
		await process_frame
		var srect: Rect2 = scene.settings_panel.get_global_rect()
		check(srect.position.x >= 0.0 and srect.position.y >= 0.0 and srect.end.x <= 1280.0 and srect.end.y <= 720.0, "Controls & Axis overlay fits cleanly inside 1280×720 (%.0f..%.0f)" % [srect.position.y, srect.end.y])

	# Toggle Flight Sim preset & test interactive key capture right inside the panel!
	scene.control_settings.apply_preset("flight_sim")
	scene.settings_panel.sync_from(scene.control_settings)
	scene._on_controls_changed()
	check(scene.control_hint.text.contains("W/S Pitch [INV]"), "Footer updates dynamically to display flipped W/S Pitch [INV] mapping")
	scene.settings_panel._start_rebind("interact")
	check(scene.settings_panel.is_listening(), "Clicking a key plate enters live key-listening mode")
	check(scene.settings_panel.capture_key(KEY_G), "Pressing a key captures & binds 'interact' -> G cleanly")
	check(scene.control_settings.key_for("interact") == KEY_G and scene.control_hint.text.contains("G Interact"), "Custom keybind propagates live into Cockpit HUD footer")
	await capture("controls-axis-customisation-panel")

	# Close Controls panel via Esc
	tap(KEY_ESCAPE)
	check(not scene.settings_open and not scene.settings_panel.visible, "Esc cleanly closes Controls & Axis overlay")

	# 4. Live Flight Physics Proof: Flipped Pitch, Flipped Yaw & Swapped W/S <-> Up/Down!
	scene.control_settings.reset_defaults()
	scene.sim.pos = Vector3(120.0, 120.0, -200.0)
	scene.sim.yaw = 0.0
	scene.sim.pitch = 0.0
	scene.sim.vs = 0.0
	scene.sim.speed = 42.0
	scene.sim.throttle = 0.65
	for _i in 25:
		tick(0.0, 1.0, 0.0)
	var normal_pitch: float = scene.sim.pitch
	check(normal_pitch > 0.04, "Normal pitch (+1 nose) pitches aircraft UP (%.3f)" % normal_pitch)

	# Now flip Pitch & Yaw!
	scene.control_settings.invert_pitch = true
	scene.control_settings.invert_yaw = true
	scene.sim.pos = Vector3(120.0, 120.0, -200.0)
	scene.sim.yaw = 0.0
	scene.sim.pitch = 0.0
	scene.sim.vs = 0.0
	scene.sim.speed = 42.0
	for _i in 25:
		tick(0.0, 1.0, 1.0)
	check(scene.sim.pitch < -0.04, "Flipped Pitch (invert_pitch=true) pitches aircraft DOWN on +1 nose (%.3f)" % scene.sim.pitch)
	check(scene.sim.yaw < -0.04, "Flipped Turn/Yaw (invert_yaw=true) banks aircraft LEFT on +1 turn (%.3f)" % scene.sim.yaw)

	# Verify Swap W/S <-> Up/Down routes raw_nose (+1) to throttle!
	scene.control_settings.reset_defaults()
	scene.control_settings.swap_pitch_throttle = true
	scene.sim.throttle = 0.25
	for _i in 20:
		tick(0.0, 1.0, 0.0)
	check(scene.sim.throttle > 0.40, "Swap W/S <-> Up/Down lets Up/Down increase throttle smoothly (%.2f)" % scene.sim.throttle)

	# 5. Capture upgraded riveted Forged-Brass Grand Archipelago Chart Table (M)
	scene.control_settings.reset_defaults()
	tap(KEY_M)
	check(scene.chart_view.visible and scene.chart_view.get_theme_stylebox("panel") is StyleBoxTexture, "Grand Chart Table uses Forged Brass & Riveted Iron 9-patch frame")
	await capture("forged-brass-chart-and-board")
	tap(KEY_ESCAPE)

	scene.free()
	await process_frame
	print("Milestone R7 Forged Brass UI Depth & Custom Controls suite: %d failures." % failures)
	quit(1 if failures else 0)
