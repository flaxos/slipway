extends SceneTree

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Escort = Career.Escort
const Passage = Career.Passage
const Service = Career.Service
const Charter = Career.Charter
const DT := 1.0 / 60.0
var scene
var fails := 0
var hull_contacts := 0
var capture_dir := ""
var save_path := "user://last-light-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		fails += 1
		push_error(label)

func step(power := 0.0, lift := 0.0, turn := 0.0, keys := {}) -> void:
	scene.step_controls(DT, power, lift, turn, false, keys)
	if scene.career.passage.impact:
		hull_contacts += 1

func press(code: int) -> void:
	step(0, 0, 0, {code: true})
	step()

func reach(target: Vector3, radius: float, speed: float, seconds: int) -> bool:
	var hull = scene.career.passage
	for i in 60 * seconds:
		var delta: Vector3 = target - hull.pos
		if Vector2(delta.x, delta.z).length() <= radius and absf(delta.y) < 6.0:
			return true
		var heading_error := wrapf(atan2(delta.x, -delta.z) - hull.yaw, -PI, PI)
		var want := speed * maxf(0.0, cos(heading_error))
		step(clampf((want / Passage.MAX_SPEED - hull.throttle) * 5.2, -1, 1),
			clampf(delta.y * 0.20 - hull.heave * 0.26, -0.72, 0.72),
			clampf(heading_error * 2.2 - hull.turn_rate * 1.6, -1.0, 1.0))
	return false

func home() -> void:
	var hull = scene.career.passage
	var staging := Passage.WREN_POS - Vector3(74, 0, 0)
	check(reach(staging, 11.0, 12.0, 65), "Reach the clear side of Wren’s mast")
	for i in 60 * 65:
		if hull.mooring_status(Passage.WREN).is_empty():
			break
		var delta: Vector3 = Passage.WREN_POS - hull.pos
		var bias := clampf(delta.z * 0.045, -0.34, 0.34)
		var error := wrapf(Passage.WREN_YAW + bias - hull.yaw, -PI, PI)
		var want := clampf(delta.x * 0.29, -3.0, 13.0) * maxf(0.0, cos(error))
		step(clampf((want / Passage.MAX_SPEED - hull.throttle) * 5.2, -1, 1),
			clampf(delta.y * 0.20 - hull.heave * 0.27, -0.73, 0.73),
			clampf(error * 2.2 - hull.turn_rate * 1.65, -1.0, 1.0))
	check(hull.mooring_status(Passage.WREN).is_empty(), "Reach the slow aligned mooring box")
	press(KEY_U)
	check(hull.berth == Passage.WREN, "Return physically to Wren’s mast")

func start_preview() -> void:
	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	scene.save_path = save_path
	check(scene.no_save and scene.career.can_take_escort(), "Normal launcher opens the disposable Wren escort offer")

func reload() -> void:
	check(scene.career.save_file(scene.sim.snapshot(), save_path) == OK, "Write isolated escort logbook")
	scene.career = Career.new()
	scene.load_career()
	step()

func capture(name: String) -> void:
	if capture_dir.is_empty():
		return
	for i in 14:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and frame.get_size() == Vector2i(1280, 720), "Native 1280×720 " + name)
	if frame != null:
		check(frame.save_png(capture_dir.path_join(name + ".png")) == OK, "Save " + name)

func take_job(key: int) -> void:
	press(KEY_J)
	press(KEY_6)
	press(key)
	check(scene.career.escort.stage == Escort.Stage.MUSTER, "Accept explicitly on the risk briefing")
	press(KEY_Y)
	press(KEY_U)
	check(scene.career.passage.occupied() and not scene.career.passage.moored(), "Crew hoists aboard the escort carrier")
	check(reach(Vector3(-79, 72, -354), 15.5, 19.0, 42), "Sail to Plover’s amber muster light")
	press(KEY_F)
	check(scene.career.escort.stage == Escort.Stage.CROSSING, "Rally Plover using the actual helm controls")

func stores_delivered() -> void:
	check(scene.career.escort.route == Escort.Route.LEE, "Saved choice selects the longer sheltered dogleg")
	var start: float = scene.career.clock
	var signaled := false
	for i in 60 * 95:
		var escort = scene.career.escort
		var hull = scene.career.passage
		if escort.return_pending():
			break
		if not signaled and escort.threat_active(hull.pos) and escort.over_water(hull.pos, escort.sample(escort.traveled)) <= Escort.WATCH_RANGE:
			check(scene.escort_view.corsair.visible, "Disclosed Corsair shows a readable silhouette")
			if not capture_dir.is_empty():
				scene.flash_time = 0.0
				step()
				var boat: Vector3 = escort.sample(escort.traveled)
				scene.cam.position = boat + Vector3(53, 35, 54)
				scene.cam.look_at(boat + Vector3(-8, 31, -10))
				await capture("last-light-challenge")
			press(KEY_P)
			check(escort.steam_used, "Steam whistle is available once when near the crew")
			var expiry: float = escort.whistle_until
			press(KEY_P)
			check(is_equal_approx(escort.whistle_until, expiry), "The same reserve cannot be used twice")
			var progress: float = escort.traveled
			reload()
			check(scene.career.escort.stage == Escort.Stage.CROSSING and scene.career.escort.steam_used
				and scene.career.escort.traveled >= progress and scene.escort_view.corsair.visible, "Reload resumes the opt-in, moving crew and spent whistle")
			signaled = true
			continue
		var aim: Vector3 = escort.sample(escort.traveled + 24.0) + Vector3.UP * 70.0
		var delta: Vector3 = aim - hull.pos
		var error := wrapf(atan2(delta.x, -delta.z) - hull.yaw, -PI, PI)
		var want := clampf(Vector2(delta.x, delta.z).length() * 0.33, 3.0, 13.0) * maxf(0.0, cos(error))
		step(clampf((want / Passage.MAX_SPEED - hull.throttle) * 5.2, -1.0, 1.0),
			clampf(delta.y * 0.20 - hull.heave * 0.26, -0.7, 0.7), clampf(error * 2.2 - hull.turn_rate * 1.6, -1.0, 1.0))
	check(signaled and scene.career.escort.truce_seen and scene.career.escort.stage == Escort.Stage.SAFE_RETURN
		and not scene.escort_view.corsair.visible, "Escort gets across truce water and turns off pursuit")
	print("Cover crossing: %.2f s, %d hull contacts." % [scene.career.clock - start, hull_contacts])
	check(scene.career.scrip == 0 and not scene.escort_view.stores.visible, "No reward until the escort is reported home")
	home()
	check(scene.career.escort.stage == Escort.Stage.COMPLETE and scene.career.scrip == Escort.PAY
		and scene.escort_view.stores.visible, "Mooring pays once and opens the working night stores")
	if not capture_dir.is_empty():
		scene.cam.position = Vector3(9, 24, -263)
		scene.cam.look_at(Vector3(68, 17, -341))
		await capture("plover-home-at-wrens")
	reload()
	check(scene.career.escort.stage == Escort.Stage.COMPLETE and scene.escort_view.plover.visible
		and not scene.escort_view.corsair.visible and scene.career.scrip == Escort.PAY, "Saved aftermath restores the actual pier and Plover")
	press(KEY_B)
	press(KEY_F)
	check(scene.career.scrip == Escort.PAY, "Repeat debrief cannot pay twice")

func retreat_case() -> void:
	take_job(KEY_4)
	check(scene.career.escort.route == Escort.Route.OPEN, "Direct reach is a distinct, explicit choice")
	for i in 60 * 5:
		step()
		if scene.escort_view.corsair.visible:
			break
	check(scene.escort_view.corsair.visible, "Direct route encounters the disclosed signaller")
	press(KEY_X)
	check(scene.career.escort.stage == Escort.Stage.WITHDRAWAL and not scene.escort_view.corsair.visible, "Break contact suppresses the encounter immediately")
	reload()
	check(scene.career.escort.stage == Escort.Stage.WITHDRAWAL and not scene.escort_view.corsair.visible, "Reload after retreat cannot rearm pursuit")
	home()
	check(scene.career.escort.stage == Escort.Stage.RETREATED and scene.career.scrip == 0
		and not scene.career.escort.strain, "Wren’s records the safe retreat, checks the rig and awards no cargo fare")
	press(KEY_B)
	press(KEY_J)
	press(KEY_1)
	check(scene.career.charter.accepted == Charter.MAIL and not scene.escort_view.corsair.visible,
		"Peaceful charters remain available and peaceful after retreat")

func fixtures() -> void:
	var loss := Escort.new()
	check(loss.accept(Escort.Route.OPEN) and loss.rally(Escort.MUSTER_POINT, true), "Set up an escort loss fixture")
	for i in 60 * 3:
		loss.tick(DT, 220 + i * DT, Escort.MUSTER_POINT)
	check(loss.threat_active(Escort.MUSTER_POINT) and not loss.threat_active(Vector3(92, 72, -350)),
		"The active signaller is visible from the crossing and suppressed in Wren’s neutral water")
	for i in 60 * 10:
		loss.tick(DT, 225 + i * DT, Vector3(79, 74, -338))
	check(loss.stage == Escort.Stage.LOST_RETURN and loss.strain and loss.engine_limit() < 0.8
		and not loss.threat_active(Escort.MUSTER_POINT), "Lost visual contact causes withdrawal, strain and an end to the challenge")
	check(not loss.debrief().is_empty() and loss.stage == Escort.Stage.LOST
		and loss.engine_limit() == 1.0 and loss.can_accept(), "Loss debrief clears strain and unlocks a retry")
	var lee := Escort.new()
	lee.accept(Escort.Route.LEE)
	check(lee.route_length() > loss.route_length(), "The sheltered option trades distance for cover")
	var open_run := Escort.new()
	open_run.accept(Escort.Route.OPEN)
	open_run.rally(Escort.MUSTER_POINT, true)
	for i in 60 * 3:
		open_run.tick(DT, 220 + i * DT, Escort.MUSTER_POINT)
	var before: Vector3 = open_run.sample(open_run.traveled)
	# The player is outside close escort range but still within whistle range.
	var caller := Vector3(-157, 72, -338)
	check(not open_run.covering(caller, 224.0), "The exposed reach needs proximity or the whistle")
	for i in 60:
		open_run.tick(DT, 224 + i * DT, caller)
	var stress := open_run.pressure
	check(stress > 0.0 and not before.is_equal_approx(open_run.sample(open_run.traveled)), "Plover slows and loses resolve outside close cover")
	check(open_run.whistle(caller, 225.0, true) and open_run.covering(caller, 225.0) and open_run.pressure < stress,
		"The reserve whistle actually restores resolve and extends cover")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	fixtures()
	start_preview()
	await physics_frame
	await physics_frame
	press(KEY_J)
	press(KEY_6)
	check(scene.board_view.rows[0].text.contains("Contested") and scene.board_view.rows[1].text.contains("amber"),
		"Read threat and crossing rules before opt-in")
	press(KEY_X)
	check(scene.career.escort.stage == Escort.Stage.AVAILABLE and not scene.escort_view.corsair.visible
		and not scene.escort_view.plover.visible, "Declining does not spawn either encounter actor")
	var legacy: Dictionary = scene.career.record()
	legacy.erase("last_light_escort")
	var clone := Career.new()
	check(clone.restore(legacy) and clone.can_take_escort() and not clone.escort.underway(), "Old commissioned saves migrate quietly")
	press(KEY_6)
	press(KEY_3)
	check(scene.career.escort.stage == Escort.Stage.MUSTER and not scene.escort_view.corsair.visible, "Acceptance does not add a Corsair inside Wren’s")
	press(KEY_Y)
	press(KEY_U)
	check(reach(Vector3(-79, 72, -354), 15.5, 19, 42), "Sail the lee escort approach")
	press(KEY_F)
	await stores_delivered()
	scene.free()
	await process_frame
	start_preview()
	await physics_frame
	await physics_frame
	retreat_case()
	check(hull_contacts == 0, "Both runs remain clear of solid terrain and haven structures")
	DirAccess.remove_absolute(save_path)
	for audio in scene.audio_cues.cues.values():
		audio.stop()
	scene.free()
	await process_frame
	print("Last Light: %d failures." % fails)
	quit(1 if fails else 0)
