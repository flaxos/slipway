extends SceneTree
## Sprint P1 verification suite (headless + native 1280x720 captures).
## Exercises rigged CC0 Aviator Skeleton3D/AnimationPlayer, walk vs sprint, jump, crate carry,
## Wharf Sea Ladder & Cliff Cargo Rope Net climbing, Cove swimming, Tool Belt [1/2/3/Q],
## Harbour Skiff (`dock -> boat -> plane -> deck`) replay, moving carrier flight-deck walk,
## and BaySave round-trip persistence.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const Leviathan = preload("res://game/leviathan_carrier.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://aviator-p1-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func step(power := 0.0, nose := 0.0, turn := 0.0, walk := 0.0, walk_turn := 0.0, keys := {}, sprint := false) -> void:
	scene.step_input(DT, {
		"power": power, "nose": nose, "turn": turn,
		"walk": walk, "walk_turn": walk_turn, "sprint": sprint, "keys": keys,
	})

func tap(code: int) -> void:
	step(0.0, 0.0, 0.0, 0.0, 0.0, {code: true})
	step()

func capture(id: String) -> void:
	if capture_dir.is_empty():
		return
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "Native 1280x720 frame " + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(id + ".png")) == OK, "Saved capture " + id)

func boot(clean_save := true) -> void:
	if clean_save and FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = save_path
	scene.no_save = false
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

func steer_walk_to(target: Vector3, max_ticks := 240, sprint := false, stop_dist := 1.4) -> void:
	for _i in max_ticks:
		var delta: Vector3 = target - scene.pilot_walk.pos
		var flat := Vector2(delta.x, delta.z)
		if flat.length() <= stop_dist:
			break
		var want := atan2(delta.x, -delta.z)
		var err := wrapf(want - float(scene.pilot_walk.yaw), -PI, PI)
		step(0.0, 0.0, 0.0, 1.0 if absf(err) < 0.7 else 0.25, clampf(err * 2.5, -1.0, 1.0), {}, sprint)

func _frame_cam(look_at_pos: Vector3, cam_pos: Vector3) -> void:
	if capture_dir.is_empty() or scene.cam == null:
		return
	scene.cam.global_position = cam_pos
	scene.cam.look_at(look_at_pos)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)

	await boot(true)

	# 1. Rigged CC0 Aviator Skeleton3D + required AnimationPlayer clips + Tool Belt [1/2/3/Q]
	check(scene.pilot_walk.has_skeleton_and_animations(), "Aviator loaded CC0 Skeleton3D + AnimationPlayer")
	for clip in ["Idle_Loop", "Walk_Loop", "Sprint_Loop", "Jump_Start", "Jump_Loop", "Climb_Idle", "Climb_Loop", "Swim_Idle_Loop", "Swim_Fwd_Loop", "Carry_Idle", "Carry_Walk", "Row_Loop", "Swing_Tool", "Idle_Torch_Loop"]:
		check(scene.pilot_walk.has_animation(clip), "Animation clip present: " + clip)

	check(scene.pilot_walk.tool_slot == 0 and scene.pilot_walk.active_tool_name() == "Hammer", "Starts with Hammer equipped")
	tap(KEY_2)
	check(scene.pilot_walk.tool_slot == 1 and scene.pilot_walk.active_tool_name() == "Hook", "Key 2 equips Hook")
	tap(KEY_3)
	check(scene.pilot_walk.tool_slot == 2 and scene.pilot_walk.active_tool_name() == "Lantern", "Key 3 equips Lantern")
	tap(KEY_Q)
	check(scene.pilot_walk.tool_slot == 0, "Key Q cycles belt cleanly back to Hammer")
	tap(KEY_3)
	# Frame Aviator cleanly in open Wharf T-Head bay view holding lit Brass Lantern forward (zero foreground piling occlusion)
	scene.pilot_walk.pos = FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 10.6)
	scene.pilot_walk.yaw = 0.22
	for _i in 24:
		step()
	_frame_cam(scene.pilot_walk.pos + Vector3(0.0, 1.05, 0.0), scene.pilot_walk.pos + Vector3(-2.4, 1.65, -2.5))
	await capture("p1-01-wharf-aviator-belt")

	# 2. Walk vs Sprint vs Jump
	scene.pilot_walk.yaw = PI  # walk south along Wharf center (z=13..50) cleanly
	var p0: Vector3 = scene.pilot_walk.pos
	for _i in 45:
		step(0.0, 0.0, 0.0, 1.0, 0.0, {}, false)
	var walk_dist: float = Vector2(scene.pilot_walk.pos.x - p0.x, scene.pilot_walk.pos.z - p0.z).length()
	var p1: Vector3 = scene.pilot_walk.pos
	for _i in 45:
		step(0.0, 0.0, 0.0, 1.0, 0.0, {KEY_SHIFT: true}, true)
	var sprint_dist: float = Vector2(scene.pilot_walk.pos.x - p1.x, scene.pilot_walk.pos.z - p1.z).length()
	check(walk_dist > 4.0 and walk_dist < 6.0, "Walk speed verified (45f -> %.2f m)" % walk_dist)
	check(sprint_dist > walk_dist * 1.48, "Sprint speed beats walk (%.2f m vs %.2f m)" % [sprint_dist, walk_dist])

	step(0.0, 0.0, 0.0, 0.0, 0.0, {KEY_SPACE: true})
	check(not scene.pilot_walk.grounded and scene.pilot_walk.vy > 5.0, "Space triggers aviator jump")
	for _i in 65:
		step()
	check(scene.pilot_walk.grounded, "Aviator lands cleanly back on wharf")

	# 3. Pick up crate [F], carry slower, drop [F]
	steer_walk_to(FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 10.4), 240, true, 1.0)
	steer_walk_to(FirstLightBay.CENTER + Vector3(3.4, FirstLightBay.DECK_Y, 10.2), 180, true, 1.0)
	tap(KEY_F)
	check(scene.pilot_walk.is_carrying(), "F picks up Wharf Timber Crate")
	scene.pilot_walk.yaw = -PI * 0.5  # clear horizontal room across Wharf T-Head (-6..6)
	var pc0: Vector3 = scene.pilot_walk.pos
	for _i in 45:
		step(0.0, 0.0, 0.0, 1.0, 0.0, {KEY_SHIFT: true}, true)
	var carry_dist: float = Vector2(scene.pilot_walk.pos.x - pc0.x, scene.pilot_walk.pos.z - pc0.z).length()
	check(carry_dist < walk_dist * 0.78, "Carrying crate slows aviator & disables sprint (%.2f m vs %.2f m)" % [carry_dist, walk_dist])
	# Front 3/4 close-up on open Wharf T-Head planks with zero foreground pilings
	scene.pilot_walk.yaw = PI * 0.65
	step(0.0, 0.0, 0.0, 1.0, 0.0)
	_frame_cam(scene.pilot_walk.pos + Vector3(0.2, 1.05, 0.0), scene.pilot_walk.pos + Vector3(2.1, 1.65, 2.2))
	await capture("p1-02-crate-carry-on-wharf")
	tap(KEY_F)
	check(not scene.pilot_walk.is_carrying(), "F sets carried crate cleanly down")

	# 4. Climb Beach Cliff Cargo Rope Net -> Cliff Lookout (10.6 m)
	scene.pilot_walk.enter(FirstLightBay.CENTER + Vector3(12.0, FirstLightBay.BEACH_Y, 83.2), PI, "pontoon", "First Light Beach", scene.pilot_walk.pos, Vector2(12000.0, 12000.0), FirstLightBay.BEACH_Y, scene.sim.pos)
	step()
	tap(KEY_F)
	check(scene.pilot_walk.travel_state == "climb", "F starts climbing Cliff Cargo Rope Net")
	for _i in 72:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(scene.pilot_walk.pos.y > 4.5 and scene.pilot_walk.travel_state == "climb", "Mid-climb height %.2f m on Rope Net" % scene.pilot_walk.pos.y)
	_frame_cam(scene.pilot_walk.pos + Vector3(0.0, 1.0, 0.5), scene.pilot_walk.pos + Vector3(-4.2, 1.2, -5.2))
	await capture("p1-03-cliff-cargo-net-climb")
	for _i in 110:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(scene.pilot_walk.travel_state == "ground" and scene.pilot_walk.pos.y >= FirstLightBay.LOOKOUT_Y - 0.15, "Topped out onto Cliff Lookout Deck (y=%.2f)" % scene.pilot_walk.pos.y)

	# 5. Wharf Sea Ladder down into Cove Swim -> swim -> climb Wharf Sea Ladder back up
	scene.pilot_walk.enter(FirstLightBay.CENTER + Vector3(-5.3, FirstLightBay.DECK_Y, 9.5), -PI * 0.5, "pontoon", "Wharf T-Head", scene.pilot_walk.pos, Vector2(12000.0, 12000.0), FirstLightBay.DECK_Y, scene.sim.pos)
	step()
	tap(KEY_F)
	check(scene.pilot_walk.travel_state == "climb", "F engages Wharf Sea Ladder from T-Head")
	for _i in 40:
		step(0.0, 0.0, 0.0, -1.0, 0.0)
	check(scene.pilot_walk.travel_state == "swim" and scene.pilot_walk.pos.y < 0.0, "Descending sea ladder enters bay swimming")
	scene.pilot_walk.yaw = -PI * 0.45  # swim west-northwest into open turquoise cove water beside Wharf Sea Ladder & Harbour Skiff
	for _i in 50:
		step(0.0, 0.0, 0.0, 1.0, 0.0, {KEY_SHIFT: true}, true)
	check(scene.pilot_walk.travel_state == "swim" and scene.pilot_walk.pos.x < FirstLightBay.CENTER.x - 10.0, "Aviator swims smoothly through open cove water (x=%.2f)" % scene.pilot_walk.pos.x)
	_frame_cam(scene.pilot_walk.pos + Vector3(1.2, 0.25, 0.6), scene.pilot_walk.pos + Vector3(-3.8, 2.2, -2.4))
	await capture("p1-04-cove-swim-beside-skiff")

	# Climb Sea Ladder back onto Wharf from water
	scene.pilot_walk.pos = FirstLightBay.CENTER + Vector3(-7.4, -0.35, 9.5)
	step()
	tap(KEY_F)
	check(scene.pilot_walk.travel_state == "climb", "Can grab Wharf Sea Ladder directly while swimming")
	for _i in 40:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(scene.pilot_walk.travel_state == "ground" and scene.pilot_walk.pos.y >= FirstLightBay.DECK_Y - 0.1, "Climbed Sea Ladder out of water back onto Wharf")

	# 6. Full Traversal Replay: DOCK -> BOAT (Harbour Skiff) -> PLANE (Albatross) -> DECK (310 m Carrier Flight Deck)
	steer_walk_to(FirstLightBay.CENTER + Vector3(-2.1, FirstLightBay.DECK_Y, 17.5), 180, true, 1.8)
	tap(KEY_E)
	check(scene.mode == "boat" and scene.skiff.seated, "Dock -> Boat: E boards Harbour Skiff from Wharf")

	# Steer Harbour Skiff north clear around Wharf T-Head ((-10, 0) -> (+13, 1)), then into moored Albatross!
	var stage := 0
	for _i in 240:
		var wp: Vector3 = scene.sim.pos
		if stage == 0:
			wp = FirstLightBay.CENTER + Vector3(-10.0, 0.0, 0.5)
			if Vector2(scene.skiff.pos.x - wp.x, scene.skiff.pos.z - wp.z).length() < 4.0:
				stage = 1
		elif stage == 1:
			wp = FirstLightBay.CENTER + Vector3(12.0, 0.0, 0.5)
			if Vector2(scene.skiff.pos.x - wp.x, scene.skiff.pos.z - wp.z).length() < 5.0:
				stage = 2
		var to_plane: Vector3 = wp - scene.skiff.pos
		var want := atan2(to_plane.x, -to_plane.z)
		var err := wrapf(want - float(scene.skiff.yaw), -PI, PI)
		step(0.0, 0.0, 0.0, 1.0, clampf(err * 2.4, -1.0, 1.0), {}, false)
		if stage >= 1 and scene.skiff.pos.x > FirstLightBay.CENTER.x - 1.0 and scene.skiff.pos.z < FirstLightBay.CENTER.z + 5.0 and not is_zero_approx(float(_i)):
			pass
		if _i == 115:
			_frame_cam(scene.skiff.pos + Vector3(0.5, 0.6, 0.5), scene.skiff.pos + Vector3(-4.2, 2.4, -4.6))
			await capture("p1-05-harbour-skiff-to-albatross")
		if scene.boat_near_craft() and _i > 120:
			break
	check(scene.boat_near_craft(), "Harbour Skiff pulls alongside Albatross")
	tap(KEY_E)
	check(scene.mode == "craft" and not scene.skiff.seated, "Boat -> Plane: E steps straight from Harbour Skiff into Albatross")

	# Plane -> 310 m Moving Carrier Flight Deck + Step out ON FOOT!
	var cfwd := Vector3(sin(scene.carrier.yaw), 0.0, -cos(scene.carrier.yaw))
	var touch_pt: Vector3 = scene.carrier.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y + 0.65, 36.0))
	scene.sim.pos = touch_pt - cfwd * 32.0 + Vector3.UP * 2.0
	scene.sim.yaw = scene.carrier.yaw
	scene.sim.pitch = -0.02
	scene.sim.roll = 0.0
	scene.sim.speed = scene.carrier.speed + 8.5
	scene.sim.vs = -1.6
	scene.sim.throttle = 0.05
	scene.sim.wet = false
	scene.sim.on_step = false
	scene.sim.on_deck = false
	for _i in 160:
		step(-1.0, 0.0, 0.0)
		if scene.sim.on_deck and scene.sim.speed <= scene.DECK_ASHORE_SPEED:
			break
	check(scene.sim.on_deck, "Albatross touched down on 310 m CSS Sovereign Dawn flight deck")
	tap(KEY_E)
	check(scene.mode == "foot" and scene.pilot_walk.surface_kind == "carrier" and scene.pilot_walk.pos.y > 200.0, "Plane -> Deck: Stepped out on foot onto moving carrier flight deck")
	var start_carrier: Vector3 = scene.carrier.pos
	scene.pilot_walk.yaw = scene.carrier.yaw
	for _i in 45:
		step(0.0, 0.0, 0.0, 1.0, 0.0, {KEY_SHIFT: true}, true)
	check(scene.carrier.pos.distance_to(start_carrier) > 6.0 and scene.carrier.is_on_deck(scene.pilot_walk.pos), "Aviator walks reliably on moving 310 m flight deck (%+.1f m carrier travel)" % scene.carrier.pos.distance_to(start_carrier))
	# Frame Aviator running beside parked Albatross on timber flight deck
	var c_fwd := Vector3(sin(scene.carrier.yaw), 0.0, -cos(scene.carrier.yaw))
	var c_right := Vector3(cos(scene.carrier.yaw), 0.0, sin(scene.carrier.yaw))
	_frame_cam(scene.pilot_walk.pos.lerp(scene.sim.pos, 0.35) + Vector3.UP * 1.1, scene.pilot_walk.pos + c_fwd * 4.5 + c_right * 5.2 + Vector3.UP * 2.1)
	await capture("p1-06-carrier-deck-on-foot")

	# Re-board Albatross from Carrier Deck
	tap(KEY_E)
	check(scene.mode == "craft", "Re-boarded Albatross cleanly from moving carrier flight deck")

	# 7. Save/Reload round-trip (boat mode + skiff coords + tool_slot + scrip == 0)
	scene.mode = "boat"
	scene.skiff.pos = FirstLightBay.CENTER + Vector3(1.5, 0.0, 20.0)
	scene.pilot_walk.set_tool_slot(2)
	scene._save_now()
	scene.queue_free()
	await process_frame
	await process_frame
	await boot(false)
	check(scene.load_status == "ok" and scene.mode == "boat", "Cold reload restores boat mode")
	check(scene.pilot_walk.tool_slot == 2, "Cold reload restores equipped tool belt slot")
	check(scene.skiff.pos.distance_to(FirstLightBay.CENTER + Vector3(1.5, 0.0, 20.0)) < 0.25, "Cold reload restores Harbour Skiff position")
	check(scene.save.scrip == 0, "Zero scrip stays 0")

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	if failures > 0:
		push_error("aviator_traversal_test failed with %d error(s)" % failures)
		quit(1)
		return
	print("PASS: aviator_traversal_test (rigged CC0 skeleton+anims, sprint/jump, crate carry, cliff net + sea ladder climb, swim, tool belt [1/2/3/Q], dock->boat->plane->carrier deck replay, save round-trip)")
	quit(0)
