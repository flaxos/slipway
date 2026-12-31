extends SceneTree
## Boot-to-bay suite (harbour-builder pivot S0), headless and native.
## Proves: the main scene boots free-roam on foot into First Light Bay with no mission board, the kept
## hub scenery is present, the aviator can't walk on water, walks the wharf and boards the Albatross,
## takes off out of the cove, flies, lands, taxis back and steps ashore with zero shore contacts,
## scrip stays zero (no errands), the bay save round-trips on cold reload, and a corrupt save is
## protected (never overwritten). Pass `-- --captures=<dir>` on a graphical run for native captures.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://bay-boot-%d.json" % OS.get_process_id()
var keys_down := {}

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func step(power := 0.0, nose := 0.0, turn := 0.0, walk := 0.0, walk_turn := 0.0, keys := {}) -> void:
	scene.step_input(DT, {"power": power, "nose": nose, "turn": turn, "walk": walk, "walk_turn": walk_turn, "keys": keys})

func tap(code: int) -> void:
	step(0.0, 0.0, 0.0, 0.0, 0.0, {code: true})
	step()

func capture(id: String) -> void:
	if capture_dir.is_empty():
		return
	for _i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "Native 1280x720 frame " + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(id + ".png")) == OK, "Saved capture " + id)

func boot() -> void:
	scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = save_path
	scene.no_save = false
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

func local(p: Vector3) -> Vector3:
	return p - FirstLightBay.CENTER

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	await boot()

	# 1. Fresh boot: on foot in First Light Bay, no missions, hubs present.
	check(scene.load_status == "missing" and not scene.save_blocked, "Fresh boot with no bay save")
	check(scene.mode == "foot" and scene.pilot_walk.active, "Boots free-roam on foot")
	check(scene.pilot_walk.pos.distance_to(FirstLightBay.FOOT_SPAWN) < 0.5, "Spawns on First Light Bay's wharf")
	check(scene.sim.pos.distance_to(FirstLightBay.MOORING) < 0.5 and scene.sim.wet, "Battered Albatross is moored afloat beside the wharf")
	check(scene.get_node_or_null("FirstLightBay") != null, "First Light Bay scenery is built")
	for hub in ["WrensGrotto", "KilnBay", "PortOrlov", "FarLantern", "Bellwater", "BentProp", "LivingSlipway", "BlackwaterCove", "GrandArchipelago", "SovereignDawn"]:
		check(scene.get_node_or_null(hub) != null, "Kept authored hub present: " + hub)
	check(scene.get("career") == null and scene.get("board_view") == null, "No career or job board exists in the new runtime")
	check(scene.save.scrip == 0 and scene.save.trade_income == 0, "No scrip at start")
	var bay_node: Node3D = scene.get_node("FirstLightBay")
	check(bay_node.salvage_piles.size() >= 5, "Salvage piles wait on the beach for P3")
	await capture("s0-01-on-foot-first-light-wharf")

	# 2. The aviator can't stroll across the sea.
	var start_pos: Vector3 = scene.pilot_walk.pos
	scene.pilot_walk.yaw = PI * 0.5   # face east, straight off the side of the wharf
	for i in 90:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(scene.walkable_at(scene.pilot_walk.pos), "Walking off the wharf edge is blocked (still on a surface)")
	check(absf(local(scene.pilot_walk.pos).x) <= 2.3, "Aviator stays within the wharf's width")
	check(scene.pilot_walk.pos.distance_to(start_pos) < 3.0, "Aviator did not walk onto the water")

	# 3. Walk the wharf to the T-head and board.
	var target := FirstLightBay.CENTER + Vector3(4.5, 1.05, 9.5)
	for i in 900:
		if scene.near_craft() and not scene.near_skiff():
			break
		var to_t: Vector3 = target - scene.pilot_walk.pos
		var want: float = atan2(to_t.x, -to_t.z)
		var err: float = wrapf(want - float(scene.pilot_walk.yaw), -PI, PI)
		step(0.0, 0.0, 0.0, 1.0 if absf(err) < 0.6 else 0.15, clampf(err * 3.0, -1.0, 1.0))
	check(scene.near_craft(), "Walked the wharf to within boarding range of the Albatross")
	await capture("s0-02-boarding-range-albatross")
	tap(KEY_E)
	check(scene.mode == "craft" and not scene.pilot_walk.active, "E boards the Albatross")
	check(FileAccess.file_exists(save_path), "Boarding writes the bay save")

	# 4. Take off north out of the cove.
	var contacts_before: int = scene.contacts
	for i in 1500:
		var climb: float = 1.0 if scene.sim.speed > 30.0 else 0.0
		step(1.0, climb, 0.0)
		if not scene.sim.wet and scene.sim.pos.y > 45.0:
			break
	check(not scene.sim.wet and scene.sim.pos.y > 30.0, "Albatross lifts off and climbs out of First Light Bay")
	check(scene.contacts == contacts_before, "Clean takeoff with zero shore contacts")
	await capture("s0-03-airborne-over-first-light-bay")

	# 5. Fly a circuit and come back to land heading south into the cove.
	var approach := [
		FirstLightBay.CENTER + Vector3(150.0, 55.0, -380.0),
		FirstLightBay.CENTER + Vector3(15.5, 40.0, -520.0),
		FirstLightBay.CENTER + Vector3(15.5, 12.0, -360.0),
	]
	for wp in approach:
		for i in 2400:
			var to_w: Vector3 = wp - scene.sim.pos
			if Vector2(to_w.x, to_w.z).length() < 25.0:
				break
			var want_yaw: float = atan2(to_w.x, -to_w.z)
			var yerr: float = wrapf(want_yaw - float(scene.sim.yaw), -PI, PI)
			var t_rem: float = maxf(1.0, Vector2(to_w.x, to_w.z).length() / maxf(15.0, float(scene.sim.speed)))
			var want_vs: float = clampf(to_w.y / t_rem, -6.0, 4.0)
			var nose: float = clampf((want_vs - float(scene.sim.vs)) * 0.4, -1.0, 1.0)
			var pwr: float = 0.6 if float(scene.sim.speed) < 34.0 else (-0.6 if float(scene.sim.speed) > 40.0 else 0.0)
			step(pwr, nose, clampf(yerr * 2.2, -1.0, 1.0))
	# Flare and splash down in the cove mouth.
	for i in 2400:
		if scene.sim.wet:
			break
		var to_c: Vector3 = FirstLightBay.CENTER + Vector3(15.5, 0.9, -200.0) - scene.sim.pos
		var yerr2: float = wrapf(atan2(to_c.x, -to_c.z) - float(scene.sim.yaw), -PI, PI)
		var nose2: float = 0.45 if (scene.sim.pos.y < 6.0 and float(scene.sim.vs) < -2.6) else -0.35
		step(-1.0 if scene.sim.pos.y < 14.0 else 0.0, nose2, clampf(yerr2 * 2.2, -1.0, 1.0))
	check(scene.sim.wet, "Albatross splashes down back in First Light Bay")
	check(scene.sim.landed and not str(scene.last_landing_grade).is_empty(), "Landing is graded (%s)" % scene.last_landing_grade)
	# Coast off the landing speed, then taxi in to the mooring alongside the T-head.
	for i in 2400:
		if float(scene.sim.speed) < 6.0:
			break
		var to_lane: Vector3 = FirstLightBay.CENTER + Vector3(15.5, 0.9, 0.0) - scene.sim.pos
		step(-1.0, 0.0, clampf(wrapf(atan2(to_lane.x, -to_lane.z) - float(scene.sim.yaw), -PI, PI) * 2.5, -1.0, 1.0))
	var taxi_pts := [FirstLightBay.CENTER + Vector3(15.5, 0.9, -40.0), FirstLightBay.MOORING]
	for tp in taxi_pts:
		for i in 4800:
			if tp == FirstLightBay.MOORING and scene.can_step_ashore():
				break
			var to_m: Vector3 = tp - scene.sim.pos
			var dist: float = Vector2(to_m.x, to_m.z).length()
			if tp != FirstLightBay.MOORING and dist < 6.0:
				break
			var yerr3: float = wrapf(atan2(to_m.x, -to_m.z) - float(scene.sim.yaw), -PI, PI)
			var want_spd: float = 1.6 if (tp == FirstLightBay.MOORING and dist < 25.0) else 5.0
			var pwr3: float = 0.5 if float(scene.sim.speed) < want_spd - 0.3 else (-1.0 if float(scene.sim.speed) > want_spd + 0.3 else 0.0)
			if tp == FirstLightBay.MOORING and dist < 3.0:
				pwr3 = -1.0
			step(pwr3, 0.0, clampf(yerr3 * 2.5, -1.0, 1.0) if dist > 3.0 else 0.0)
	check(scene.contacts == contacts_before, "Whole circuit flown and taxied with zero shore contacts (got %d)" % (scene.contacts - contacts_before))
	check(scene.can_step_ashore(), "Taxied alongside the wharf slowly enough to step ashore")
	await capture("s0-04-taxi-back-alongside-wharf")
	tap(KEY_E)
	check(scene.mode == "foot" and scene.pilot_walk.active, "E steps ashore")
	check(FirstLightBay.walkable_floor(scene.pilot_walk.pos) > -100.0, "Stepped ashore onto a real walkable surface (%s)" % scene.pilot_walk.surface_name)
	check(scene.save.scrip == 0, "Flying and landing award no scrip (no errands)")

	# 6. Cold reload restores exactly where we left the aviator and the seaplane.
	var foot_before: Vector3 = scene.pilot_walk.pos
	var craft_before: Vector3 = scene.sim.pos
	scene._save_now()
	scene.queue_free()
	await process_frame
	await boot()
	check(scene.load_status == "ok", "Bay save loads on cold reload")
	check(scene.mode == "foot" and scene.pilot_walk.pos.distance_to(foot_before) < 0.05, "Cold reload restores the aviator on foot")
	check(scene.sim.pos.distance_to(craft_before) < 0.05, "Cold reload restores where the Albatross was left")

	# 7. A corrupt save is protected and never overwritten.
	scene.queue_free()
	await process_frame
	var corrupt := "{\"format\": \"slipway-bay\", \"version\": 1, \"clock\": 10, \"mode\": \"teleport\"}"
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	f.store_string(corrupt)
	f.close()
	await boot()
	check(scene.load_status == "rejected" and scene.save_blocked, "Corrupt bay save is rejected and saving is blocked")
	check(scene.mode == "foot" and scene.pilot_walk.pos.distance_to(FirstLightBay.FOOT_SPAWN) < 0.5, "Rejected save boots a fresh bay")
	for i in 30:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	scene._save_now()
	check(FileAccess.get_file_as_string(save_path) == corrupt, "Rejected save file is left byte-for-byte untouched")

	scene.queue_free()
	await process_frame
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	if failures == 0:
		print("PASS: bay_boot_test (boot on foot, wharf walk, board, takeoff, circuit, landing, step ashore, reload, corrupt-save protection)")
		quit(0)
	else:
		push_error("bay_boot_test failed with %d error(s)" % failures)
		quit(1)
